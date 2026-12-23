import Foundation
import OSLog
import TonusCore

enum SyncError: LocalizedError {
    case noAccess, notLoaded

    var errorDescription: String? {
        switch self {
        case .noAccess: String(localized: "Auf den gewählten Ordner kann nicht mehr zugegriffen werden. Bitte wähle ihn neu aus.")
        case .notLoaded: String(localized: "Die Abgleichsdatei ist noch nicht auf dieses iPhone geladen. Versuche es mit Internetverbindung noch einmal.")
        }
    }
}

/// Gleicht Daten über eine Datei in einem Ordner deiner Wahl ab, z. B. in iCloud Drive.
/// Funktioniert ohne Entwicklerkonto und ohne eigenen Server. Pro Dokument gewinnt die neueste Fassung.
enum SyncService {
    static let fileName = "Tonus-Abgleich.json"
    private static let log = Logger(subsystem: "de.tonus.app", category: "sync")

    static func bookmark(for folder: URL) throws -> Data {
        guard folder.startAccessingSecurityScopedResource() else { throw SyncError.noAccess }
        defer { folder.stopAccessingSecurityScopedResource() }
        return try folder.bookmarkData(options: .minimalBookmark)
    }

    /// Liest die Datei im Ordner, führt beide Stände zusammen und schreibt das Ergebnis zurück.
    /// Liefert die Zahl der übernommenen Änderungen und ein erneuertes Lesezeichen, falls nötig.
    static func sync(store: DocumentStore, bookmark: Data) throws -> (changes: Int, bookmark: Data?) {
        var stale = false
        let folder = try URL(resolvingBookmarkData: bookmark, bookmarkDataIsStale: &stale)
        guard folder.startAccessingSecurityScopedResource() else { throw SyncError.noAccess }
        defer { folder.stopAccessingSecurityScopedResource() }
        let changes = try exchange(store: store, file: folder.appendingPathComponent(fileName))
        log.info("Abgleich fertig, \(changes) Änderungen übernommen")
        return (changes, stale ? try? folder.bookmarkData(options: .minimalBookmark) : nil)
    }

    /// Führt eigene Daten und Datei zusammen. Eine vorhandene Datei, die sich nicht lesen lässt, bleibt unangetastet:
    /// Sie kann Daten enthalten, die es sonst nirgends mehr gibt, etwa beim ersten Abgleich auf einem neuen iPhone.
    static func exchange(store: DocumentStore, file: URL) throws -> Int {
        try? FileManager.default.startDownloadingUbiquitousItem(at: file)
        var changes = 0
        var isMissing = false
        var failure: Error?
        var coordination: NSError?
        let coordinator = NSFileCoordinator()
        coordinator.coordinate(readingItemAt: file, options: .withoutChanges, error: &coordination) { url in
            do { changes = try store.merge(Backup.decode(Data(contentsOf: url))) } catch CocoaError.fileReadNoSuchFile { isMissing = true } catch { failure = error }
        }
        if let failure { throw failure }
        if let error = coordination {
            guard error.domain == NSCocoaErrorDomain, [NSFileNoSuchFileError, NSFileReadNoSuchFileError].contains(error.code) else { throw error }
            isMissing = true
            coordination = nil
        }
        // iCloud zeigt eine noch nicht geladene Datei je nach System nur als versteckten Platzhalter.
        if isMissing, FileManager.default.fileExists(atPath: file.deletingLastPathComponent().appendingPathComponent(".\(file.lastPathComponent).icloud").path) { throw SyncError.notLoaded }
        let merged = try Backup.encode(store.records())
        coordinator.coordinate(writingItemAt: file, options: .forReplacing, error: &coordination) { url in
            do { try merged.write(to: url, options: .atomic) } catch { failure = error }
        }
        if let error = failure ?? coordination { throw error }
        return changes
    }

    /// Entfernt die Abgleichsdatei aus dem gewählten Ordner.
    static func removeFile(bookmark: Data) throws {
        var stale = false
        let folder = try URL(resolvingBookmarkData: bookmark, bookmarkDataIsStale: &stale)
        guard folder.startAccessingSecurityScopedResource() else { throw SyncError.noAccess }
        defer { folder.stopAccessingSecurityScopedResource() }
        let file = folder.appendingPathComponent(fileName)
        guard FileManager.default.fileExists(atPath: file.path) else { return }
        var failure: Error?
        var coordination: NSError?
        NSFileCoordinator().coordinate(writingItemAt: file, options: .forDeleting, error: &coordination) { url in
            do { try FileManager.default.removeItem(at: url) } catch { failure = error }
        }
        if let error = failure ?? coordination { throw error }
    }
}
