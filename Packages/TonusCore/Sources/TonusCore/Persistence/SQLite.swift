import Foundation
#if canImport(SQLite3)
import SQLite3
#else
import CSQLite
#endif

public struct SQLiteError: LocalizedError, CustomStringConvertible, Sendable {
    public let code: Int32
    public let message: String
    public var description: String { "SQLite \(code): \(message)" }
    public var errorDescription: String? { message }
}

private let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

public enum SQLValue: Sendable {
    case null, int(Int), real(Double), text(String), blob(Data)

    init(_ day: DayKey?) { self = day.map { .int($0.value) } ?? .null }
}

/// Schlanke, threadsichere Hülle um die System-Bibliothek SQLite.
public final class SQLiteDatabase: @unchecked Sendable {
    private var handle: OpaquePointer?
    private let lock = NSRecursiveLock()
    private var cache: [String: OpaquePointer] = [:]

    public init(path: String, readOnly: Bool = false) throws {
        let flags = (readOnly ? SQLITE_OPEN_READONLY : SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE) | SQLITE_OPEN_FULLMUTEX
        guard sqlite3_open_v2(path, &handle, flags, nil) == SQLITE_OK else {
            let error = lastError
            sqlite3_close_v2(handle)
            handle = nil
            throw error
        }
        sqlite3_busy_timeout(handle, 3000)
    }

    deinit {
        cache.values.forEach { sqlite3_finalize($0) }
        sqlite3_close_v2(handle)
    }

    private var lastError: SQLiteError {
        SQLiteError(code: sqlite3_errcode(handle), message: handle.map { String(cString: sqlite3_errmsg($0)) } ?? "nicht geöffnet")
    }

    public func execute(_ sql: String) throws {
        lock.lock(); defer { lock.unlock() }
        guard sqlite3_exec(handle, sql, nil, nil, nil) == SQLITE_OK else { throw lastError }
    }

    public func run(_ sql: String, _ values: [SQLValue] = []) throws {
        try query(sql, values) { _ in }
    }

    /// Führt eine Abfrage aus und ruft `row` für jede Zeile auf. Vorbereitete Anweisungen werden wiederverwendet.
    public func query(_ sql: String, _ values: [SQLValue] = [], row: (Row) throws -> Void) throws {
        lock.lock(); defer { lock.unlock() }
        let statement: OpaquePointer
        if let cached = cache.removeValue(forKey: sql) {
            statement = cached
        } else {
            var prepared: OpaquePointer?
            guard sqlite3_prepare_v2(handle, sql, -1, &prepared, nil) == SQLITE_OK, let prepared else { throw lastError }
            statement = prepared
        }
        defer {
            sqlite3_reset(statement)
            sqlite3_clear_bindings(statement)
            if let old = cache.updateValue(statement, forKey: sql) { sqlite3_finalize(old) }
        }
        for (i, value) in values.enumerated() {
            let index = Int32(i + 1)
            let result: Int32 = switch value {
            case .null: sqlite3_bind_null(statement, index)
            case let .int(v): sqlite3_bind_int64(statement, index, Int64(v))
            case let .real(v): sqlite3_bind_double(statement, index, v)
            case let .text(v): sqlite3_bind_text(statement, index, v, -1, transient)
            case let .blob(v): v.withUnsafeBytes { sqlite3_bind_blob(statement, index, $0.baseAddress, Int32($0.count), transient) }
            }
            guard result == SQLITE_OK else { throw lastError }
        }
        while true {
            switch sqlite3_step(statement) {
            case SQLITE_ROW: try row(Row(statement: statement))
            case SQLITE_DONE: return
            default: throw lastError
            }
        }
    }

    public func transaction<T>(_ body: () throws -> T) throws -> T {
        lock.lock(); defer { lock.unlock() }
        try execute("BEGIN IMMEDIATE")
        do {
            let result = try body()
            try execute("COMMIT")
            return result
        } catch {
            try? execute("ROLLBACK")
            throw error
        }
    }

    public struct Row {
        let statement: OpaquePointer

        public func isNull(_ i: Int) -> Bool { sqlite3_column_type(statement, Int32(i)) == SQLITE_NULL }
        public func int(_ i: Int) -> Int { Int(sqlite3_column_int64(statement, Int32(i))) }
        public func double(_ i: Int) -> Double { sqlite3_column_double(statement, Int32(i)) }
        public func text(_ i: Int) -> String { sqlite3_column_text(statement, Int32(i)).map { String(cString: $0) } ?? "" }

        public func data(_ i: Int) -> Data {
            let count = Int(sqlite3_column_bytes(statement, Int32(i)))
            guard count > 0, let bytes = sqlite3_column_blob(statement, Int32(i)) else { return Data() }
            return Data(bytes: bytes, count: count)
        }
    }
}
