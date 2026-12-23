import Foundation

/// Ein Datentyp, der als eigenständiges Dokument gespeichert, gesichert und abgeglichen wird.
/// Neue Felder in gespeicherten Typen müssen optional sein, damit ältere Daten lesbar bleiben.
/// Ausnahme: Typen mit Vorgabewerten, siehe `DefaultedDocument`.
public protocol StoredDocument: Codable, Sendable {
    static var kind: String { get }
    var documentID: String { get }
    var documentDay: DayKey? { get }
}

public extension StoredDocument {
    var documentDay: DayKey? { nil }
}

/// Einmaliges Dokument, dessen Felder alle einen Vorgabewert haben. `DocumentStore.load` liest auch
/// ältere und neuere Fassungen: Fehlt ein Feld oder ist es unverständlich, gilt dafür die Vorgabe.
public protocol DefaultedDocument: StoredDocument {
    init()
}

extension UserProfile: DefaultedDocument {
    public static let kind = "profile"
    public var documentID: String { "me" }
}

extension AppSettings: DefaultedDocument {
    public static let kind = "settings"
    public var documentID: String { "app" }
}

extension LocalState: DefaultedDocument {
    public static let kind = "local"
    public var documentID: String { "device" }
}

extension TrainingPlan: StoredDocument {
    public static let kind = "plan"
    public var documentID: String { id.uuidString }
}

extension WorkoutLog: StoredDocument {
    public static let kind = "workout"
    public var documentID: String { id.uuidString }
    public var documentDay: DayKey? { day }
}

extension DiaryEntry: StoredDocument {
    public static let kind = "diary"
    public var documentID: String { id.uuidString }
    public var documentDay: DayKey? { day }
}

extension WaterEntry: StoredDocument {
    public static let kind = "water"
    public var documentID: String { id.uuidString }
    public var documentDay: DayKey? { day }
}

extension CustomFood: StoredDocument {
    public static let kind = "food"
    public var documentID: String { id.uuidString }
}

extension Recipe: StoredDocument {
    public static let kind = "recipe"
    public var documentID: String { id.uuidString }
}

extension MealTemplate: StoredDocument {
    public static let kind = "mealTemplate"
    public var documentID: String { id.uuidString }
}

/// Rohform eines Dokuments für Sicherung und Abgleich.
public struct DocumentRecord: Equatable, Sendable {
    public var kind: String
    public var id: String
    public var day: Int?
    public var updated: Double
    public var isDeleted: Bool
    public var body: Data
}

/// Lokaler Dokumentenspeicher auf SQLite. Gelöschtes hinterlässt nur eine leere Marke, damit
/// der Abgleich zwischen Geräten Löschungen erkennt.
public final class DocumentStore: @unchecked Sendable {
    private let db: SQLiteDatabase
    public static let schemaVersion = 1
    /// Nur gerätegebundene Zustände, nie exportiert.
    static let localKinds: Set<String> = [LocalState.kind]

    public init(path: String) throws {
        db = try SQLiteDatabase(path: path)
        try db.execute("PRAGMA journal_mode=WAL; PRAGMA synchronous=NORMAL; PRAGMA secure_delete=ON;")
        try migrate()
    }

    private func migrate() throws {
        var version = 0
        try db.query("PRAGMA user_version") { version = $0.int(0) }
        guard version <= Self.schemaVersion else {
            throw SQLiteError(code: -1, message: "Die Daten stammen aus einer neueren App-Version.")
        }
        if version < 1 {
            try db.transaction {
                try db.execute("""
                CREATE TABLE IF NOT EXISTS document(
                    kind TEXT NOT NULL, id TEXT NOT NULL, day INTEGER, updated REAL NOT NULL,
                    deleted INTEGER NOT NULL DEFAULT 0, body BLOB NOT NULL, PRIMARY KEY(kind, id)) WITHOUT ROWID;
                CREATE INDEX IF NOT EXISTS document_day ON document(kind, day) WHERE deleted = 0;
                PRAGMA user_version = 1;
                """)
            }
        }
    }

    static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return encoder
    }()

    static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        return decoder
    }()

    private static let upsert = """
    INSERT INTO document(kind, id, day, updated, deleted, body) VALUES(?, ?, ?, ?, 0, ?)
    ON CONFLICT(kind, id) DO UPDATE SET day = excluded.day, updated = excluded.updated, deleted = 0, body = excluded.body
    """

    public func save<T: StoredDocument>(_ document: T, at date: Date = Date()) throws {
        try db.run(Self.upsert, [.text(T.kind), .text(document.documentID), SQLValue(document.documentDay), .real(date.timeIntervalSince1970), .blob(Self.encoder.encode(document))])
    }

    public func save<T: StoredDocument>(_ documents: [T], at date: Date = Date()) throws {
        guard !documents.isEmpty else { return }
        try db.transaction { for document in documents { try save(document, at: date) } }
    }

    public func delete<T: StoredDocument>(_ document: T, at date: Date = Date()) throws {
        try delete(T.self, id: document.documentID, at: date)
    }

    public func delete<T: StoredDocument>(_: T.Type, id: String, at date: Date = Date()) throws {
        try db.run("UPDATE document SET deleted = 1, updated = ?, body = x'', day = NULL WHERE kind = ? AND id = ?", [.real(date.timeIntervalSince1970), .text(T.kind), .text(id)])
    }

    public func fetch<T: StoredDocument>(_: T.Type, id: String) throws -> T? {
        var result: T?
        try db.query("SELECT body FROM document WHERE kind = ? AND id = ? AND deleted = 0", [.text(T.kind), .text(id)]) {
            result = try Self.decoder.decode(T.self, from: $0.data(0))
        }
        return result
    }

    /// Lädt Profil, Einstellungen oder Gerätezustand; ohne gespeicherte Fassung die Vorgaben.
    public func load<T: DefaultedDocument>(_: T.Type) throws -> T {
        let defaults = T()
        var body: Data?
        try db.query("SELECT body FROM document WHERE kind = ? AND id = ? AND deleted = 0", [.text(T.kind), .text(defaults.documentID)]) { body = $0.data(0) }
        guard let body else { return defaults }
        if let value = try? Self.decoder.decode(T.self, from: body) { return value }
        guard var fields = try JSONSerialization.jsonObject(with: Self.encoder.encode(defaults)) as? [String: Any],
              let stored = try JSONSerialization.jsonObject(with: body) as? [String: Any] else { return defaults }
        // Feld für Feld übernehmen, was sich lesen lässt.
        for (key, value) in stored {
            let old = fields.updateValue(value, forKey: key)
            if (try? Self.decoder.decode(T.self, from: JSONSerialization.data(withJSONObject: fields))) == nil { fields[key] = old }
        }
        return try Self.decoder.decode(T.self, from: JSONSerialization.data(withJSONObject: fields))
    }

    /// Unlesbare Einzeldokumente werden übersprungen und bleiben unverändert gespeichert.
    public func all<T: StoredDocument>(_: T.Type) throws -> [T] {
        var result: [T] = []
        try db.query("SELECT body FROM document WHERE kind = ? AND deleted = 0 ORDER BY day, updated", [.text(T.kind)]) {
            if let value = try? Self.decoder.decode(T.self, from: $0.data(0)) { result.append(value) }
        }
        return result
    }

    public func fetch<T: StoredDocument>(_: T.Type, days: ClosedRange<DayKey>) throws -> [T] {
        var result: [T] = []
        try db.query("SELECT body FROM document WHERE kind = ? AND deleted = 0 AND day BETWEEN ? AND ? ORDER BY day, updated",
                     [.text(T.kind), .int(days.lowerBound.value), .int(days.upperBound.value)]) {
            if let value = try? Self.decoder.decode(T.self, from: $0.data(0)) { result.append(value) }
        }
        return result
    }

    /// Zuletzt gespeicherte Dokumente einer Art, neueste zuerst.
    public func recent<T: StoredDocument>(_: T.Type, limit: Int) throws -> [T] {
        var result: [T] = []
        try db.query("SELECT body FROM document WHERE kind = ? AND deleted = 0 ORDER BY day DESC, updated DESC LIMIT ?", [.text(T.kind), .int(limit)]) {
            if let value = try? Self.decoder.decode(T.self, from: $0.data(0)) { result.append(value) }
        }
        return result
    }

    public func count<T: StoredDocument>(_: T.Type) throws -> Int {
        var n = 0
        try db.query("SELECT COUNT(*) FROM document WHERE kind = ? AND deleted = 0", [.text(T.kind)]) { n = $0.int(0) }
        return n
    }

    // MARK: Sicherung und Abgleich

    /// Alle Dokumente außer gerätegebundenen, inklusive Löschmarken.
    public func records(includingDeleted: Bool = true) throws -> [DocumentRecord] {
        var result: [DocumentRecord] = []
        try db.query("SELECT kind, id, day, updated, deleted, body FROM document ORDER BY kind, id") { row in
            let record = DocumentRecord(kind: row.text(0), id: row.text(1), day: row.isNull(2) ? nil : row.int(2), updated: row.double(3), isDeleted: row.int(4) == 1, body: row.data(5))
            if !Self.localKinds.contains(record.kind), includingDeleted || !record.isDeleted { result.append(record) }
        }
        return result
    }

    /// Übernimmt fremde Dokumente, sofern sie neuer sind als der eigene Stand. Liefert die Zahl der Änderungen.
    @discardableResult
    public func merge(_ records: [DocumentRecord]) throws -> Int {
        try db.transaction {
            var known: [String: Double] = [:]
            try db.query("SELECT kind, id, updated FROM document") { known[$0.text(0) + "/" + $0.text(1)] = $0.double(2) }
            var changes = 0
            for record in records where !Self.localKinds.contains(record.kind) {
                if let own = known[record.kind + "/" + record.id], own >= record.updated - 0.0005 { continue }
                try db.run("INSERT OR REPLACE INTO document(kind, id, day, updated, deleted, body) VALUES(?, ?, ?, ?, ?, ?)",
                           [.text(record.kind), .text(record.id), record.day.map { .int($0) } ?? .null, .real(record.updated), .int(record.isDeleted ? 1 : 0), .blob(record.body)])
                changes += 1
            }
            return changes
        }
    }

    /// Löscht unwiderruflich alles, auch Löschmarken und gerätegebundene Zustände.
    public func eraseEverything() throws {
        try db.execute("DELETE FROM document;")
        try db.execute("VACUUM; PRAGMA wal_checkpoint(TRUNCATE);")
    }
}
