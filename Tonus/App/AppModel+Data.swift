import Foundation
import TonusCore

/// Sicherung, Abgleich und Export.
extension AppModel {
    /// Vollständige Sicherung, auf Wunsch mit Passwort verschlüsselt.
    func makeBackup(password: String?) throws -> Data {
        let data = try Backup.encode(store.records(includingDeleted: false))
        guard let password, !password.isEmpty else { return data }
        return try BackupCrypto.encrypt(data, password: password)
    }

    static func backupName(encrypted: Bool) -> String { "Tonus-Sicherung-\(DayKey.today())" + (encrypted ? ".tonus" : ".json") }

    /// Führt eine Sicherung mit den vorhandenen Daten zusammen. Pro Eintrag gilt die neuere Fassung.
    @discardableResult
    func restore(_ data: Data, password: String?) throws -> Int {
        let plain = BackupCrypto.isEncrypted(data) ? try BackupCrypto.decrypt(data, password: password ?? "") : data
        let changes = try store.merge(Backup.decode(plain))
        reload()
        updateReminders()
        return changes
    }

    func workoutsCSV() -> Data { Backup.workoutsCSV(workouts, library: library) }

    func diaryCSV() throws -> Data { Backup.diaryCSV(try store.all(DiaryEntry.self), meals: settings.meals) }

    /// Gleicht mit dem gewählten Ordner ab. Läuft im Hintergrund, die Oberfläche bleibt bedienbar.
    func syncNow(silently: Bool = false) async {
        guard let bookmark = local.syncBookmark else { return }
        let store = store
        let result = await Task.detached(priority: .utility) { Result { try SyncService.sync(store: store, bookmark: bookmark) } }.value
        switch result {
        case let .success((changes, renewed)):
            if changes > 0 { reload() }
            updateLocal {
                $0.lastSync = Date()
                if let renewed { $0.syncBookmark = renewed }
            }
            if !silently { show(changes == 0 ? String(localized: "Alles auf dem neuesten Stand") : changes == 1 ? String(localized: "1 Änderung übernommen") : String(localized: "\(changes) Änderungen übernommen")) }
        case let .failure(error):
            log.error("Abgleich: \(error.localizedDescription, privacy: .public)")
            if !silently { report(error) }
        }
    }

    func chooseSyncFolder(_ url: URL) {
        attempt {
            let bookmark = try SyncService.bookmark(for: url)
            updateLocal { $0.syncBookmark = bookmark; $0.syncFolderName = url.lastPathComponent }
        }
        Task { await syncNow() }
    }

    func stopSync() { updateLocal { $0.syncBookmark = nil; $0.syncFolderName = nil; $0.lastSync = nil } }
}
