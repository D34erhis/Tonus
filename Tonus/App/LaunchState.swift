import Foundation
import TonusCore

/// Öffnet beim Start Datenbank und mitgelieferte Daten.
@MainActor
enum LaunchState {
    case ready(AppModel)
    case failed(message: String, database: URL?)

    static func start() -> LaunchState {
        var database: URL?
        do {
            let url = try databaseURL()
            database = url
            let store = try DocumentStore(path: url.path)
            protect(url)
            let model = AppModel(store: store, library: try ExerciseLibrary.bundled(), references: try ReferenceValues.bundled())
            #if DEBUG
            DebugSeed.fillIfRequested(model)
            #endif
            return .ready(model)
        } catch {
            return .failed(message: error.localizedDescription, database: database)
        }
    }

    private static func databaseURL() throws -> URL {
        #if DEBUG
        if DebugSeed.isUITest {
            let folder = FileManager.default.temporaryDirectory.appendingPathComponent("uitest-\(ProcessInfo.processInfo.processIdentifier)", isDirectory: true)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            return folder.appendingPathComponent("tonus.sqlite")
        }
        #endif
        let base = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        let folder = base.appendingPathComponent("Tonus", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true, attributes: [.protectionKey: FileProtectionType.completeUnlessOpen])
        return folder.appendingPathComponent("tonus.sqlite")
    }

    /// iOS verschlüsselt die Dateien, solange das iPhone gesperrt ist. Bereits geöffnet bleiben sie
    /// nutzbar, damit ein Training beim Sperren des Bildschirms sicher gespeichert wird.
    private static func protect(_ url: URL) {
        for suffix in ["", "-wal", "-shm"] {
            try? FileManager.default.setAttributes([.protectionKey: FileProtectionType.completeUnlessOpen], ofItemAtPath: url.path + suffix)
        }
    }
}
