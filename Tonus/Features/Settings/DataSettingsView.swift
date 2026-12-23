import SwiftUI
import TonusCore
import UniformTypeIdentifiers

/// Datei zum Sichern über den Dateidialog.
struct ExportFile: FileDocument {
    static let readableContentTypes: [UTType] = [.data]
    let data: Data

    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws { data = configuration.file.regularFileContents ?? Data() }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}

/// Sperre, Sicherung, Abgleich, Export und Löschen.
struct DataSettingsView: View {
    @Environment(AppModel.self) private var app
    @State private var export: (file: ExportFile, type: UTType, name: String)?
    @State private var showsExport = false
    @State private var showsBackup = false
    @State private var showsImport = false
    @State private var showsFolder = false
    @State private var encrypted: Data?
    @State private var password = ""
    @State private var confirmsErase = false
    @State private var isBusy = false

    var body: some View {
        SettingsPage(title: "Datenschutz und Daten") {
            Section {
                Text(unhyphenated: "Was du einträgst, liegt auf diesem iPhone und in deinem normalen iPhone-Backup. Es gibt kein Konto, keinen Server, keine Werbung und keine Auswertung deines Verhaltens. Solange das iPhone gesperrt ist, verschlüsselt iOS die Daten.")
            }
            lockSection
            backupSection
            syncSection
            Section {
                Button("Trainings als Tabelle (CSV)") { save(app.workoutsCSV(), .commaSeparatedText, "Tonus-Trainings-\(DayKey.today()).csv") }
                Button("Ernährung als Tabelle (CSV)") { app.attempt { save(try app.diaryCSV(), .commaSeparatedText, "Tonus-Ernaehrung-\(DayKey.today()).csv") } }
            } header: { Text("Export") } footer: { SectionNote("Öffnet sich in Numbers, Excel und anderen Tabellenprogrammen.") }
            Section {
                Button("Alle Daten löschen", role: .destructive) { confirmsErase = true }.accessibilityIdentifier("data.erase")
            } footer: { SectionNote("Entfernt Profil, Pläne, Trainings und Ernährung unwiderruflich. In Apple Health gesicherte Trainings löschst du dort.") }
        }
        .fileExporter(isPresented: $showsExport, document: export?.file, contentType: export?.type ?? .data, defaultFilename: export?.name) { result in
            switch result {
            case .success: app.show(String(localized: "Datei gesichert"))
            case let .failure(error): app.report(error)
            }
        }
        .sheet(isPresented: $showsBackup) { BackupSheet { save($0, $1, $2) } }
        .alert("Sicherung ist verschlüsselt", isPresented: Binding(get: { encrypted != nil }, set: { if !$0 { encrypted = nil } })) {
            SecureField("Passwort", text: $password)
            Button("Abbrechen", role: .cancel) { password = "" }
            Button("Wiederherstellen") { if let encrypted { restore(encrypted, password: password) }; password = "" }
        }
        .alert("Wirklich alles löschen?", isPresented: $confirmsErase) {
            Button("Auf diesem iPhone löschen", role: .destructive) { app.eraseEverything(includingSyncFile: false) }
            if app.local.syncBookmark != nil { Button("Auch die Abgleichsdatei löschen", role: .destructive) { app.eraseEverything(includingSyncFile: true) } }
            Button("Abbrechen", role: .cancel) {}
        } message: { Text(unhyphenated: "Das lässt sich nicht rückgängig machen.") }
    }

    private var lockSection: some View {
        Section {
            Toggle("Mit Face ID sperren", isOn: Binding(get: { app.local.appLock }, set: { isOn in
                Task {
                    guard AppLock.isAvailable else {
                        app.problem = AppProblem(title: String(localized: "Kein Code eingerichtet"), message: String(localized: "Richte zuerst in den iPhone-Einstellungen Face ID oder einen Code ein."))
                        return
                    }
                    if await AppLock.authenticate(String(localized: "Bestätigt die Änderung der App-Sperre.")) { app.updateLocal { $0.appLock = isOn } }
                }
            })).tint(Palette.green)
        } footer: { SectionNote("Verdeckt außerdem die Vorschau in der App-Übersicht.") }
    }

    private var backupSection: some View {
        Section {
            Button("Sicherung erstellen") { showsBackup = true }
            Button("Sicherung wiederherstellen") { showsImport = true }
                .fileImporter(isPresented: $showsImport, allowedContentTypes: [.json, .data]) { result in
                    switch result {
                    case let .success(url): read(url)
                    case let .failure(error): app.report(error)
                    }
                }
        } header: { Text("Sicherung") } footer: {
            SectionNote(verbatim: app.local.lastBackup.map { "Letzte Sicherung: \(DateText.dateTime($0)). Beim Wiederherstellen gilt pro Eintrag die neuere Fassung." } ?? "Eine Datei mit allen Daten, auf Wunsch mit Passwort verschlüsselt. Beim Wiederherstellen gilt pro Eintrag die neuere Fassung.")
        }
    }

    private var syncSection: some View {
        Section {
            if let folder = app.local.syncFolderName {
                LabeledContent("Ordner", value: folder)
                Button("Jetzt abgleichen") {
                    isBusy = true
                    Task { await app.syncNow(); isBusy = false }
                }
                .disabled(isBusy)
                Button("Abgleich beenden") { app.stopSync() }
            } else {
                Button("Ordner für Abgleich wählen") { showsFolder = true }
            }
        } header: { Text("Abgleich zwischen Geräten") } footer: {
            SectionNote(verbatim: app.local.lastSync.map { "Zuletzt abgeglichen: \(DateText.dateTime($0))" } ?? "Freiwillig. Wähle einen Ordner in iCloud Drive, dann hält Tonus dort eine gemeinsame Datei für alle deine Geräte aktuell. Diese Datei ist nicht zusätzlich verschlüsselt.")
        }
        .fileImporter(isPresented: $showsFolder, allowedContentTypes: [.folder]) { result in
            switch result {
            case let .success(url): app.chooseSyncFolder(url)
            case let .failure(error): app.report(error)
            }
        }
    }

    private func save(_ data: Data, _ type: UTType, _ name: String) {
        export = (ExportFile(data: data), type, name)
        showsExport = true
    }

    private func read(_ url: URL) {
        app.attempt {
            let hasAccess = url.startAccessingSecurityScopedResource()
            defer { if hasAccess { url.stopAccessingSecurityScopedResource() } }
            let data = try Data(contentsOf: url)
            guard BackupCrypto.isEncrypted(data) else { return restore(data, password: nil) }
            // Erst nach der Passwortfrage geht es weiter; vorher muss sich die Dateiauswahl schließen.
            Task {
                try? await Task.sleep(for: .milliseconds(600))
                encrypted = data
            }
        }
    }

    private func restore(_ data: Data, password: String?) {
        app.attempt {
            let changes = try app.restore(data, password: password)
            // Eine übernommene Erinnerung braucht auf diesem iPhone erst die Erlaubnis.
            if app.settings.reminderMinute != nil { Task { _ = await NotificationService.requestPermission() } }
            app.show(changes == 0 ? String(localized: "Alles war schon vorhanden") : changes == 1 ? String(localized: "1 Eintrag wiederhergestellt") : String(localized: "\(changes) Einträge wiederhergestellt"))
        }
    }
}

/// Passwort für eine verschlüsselte Sicherung festlegen.
private struct BackupSheet: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    let save: (Data, UTType, String) -> Void
    @State private var isEncrypted = true
    @State private var password = ""
    @State private var repeated = ""
    @State private var isWorking = false

    private var isValid: Bool { !isEncrypted || (password.count >= 8 && password == repeated) }

    var body: some View {
        NavigationStack {
            SettingsPage(title: "Sicherung") {
                Section {
                    Toggle("Mit Passwort verschlüsseln", isOn: $isEncrypted).tint(Palette.green)
                    if isEncrypted {
                        SecureField("Passwort, mindestens 8 Zeichen", text: $password).textContentType(.newPassword)
                        SecureField("Passwort wiederholen", text: $repeated).textContentType(.newPassword)
                        if !repeated.isEmpty, password != repeated { Text(unhyphenated: "Die Passwörter stimmen nicht überein.").font(.footnote).foregroundStyle(Palette.red) }
                    }
                } footer: { SectionNote(isEncrypted ? "Ohne dieses Passwort lässt sich die Sicherung nicht öffnen. Niemand kann es zurücksetzen." : "Unverschlüsselt kann jeder die Datei lesen, der sie bekommt.") }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Erstellen", action: create).disabled(!isValid || isWorking) }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func create() {
        isWorking = true
        app.attempt {
            let data = try app.makeBackup(password: isEncrypted ? password : nil)
            app.updateLocal { $0.lastBackup = Date() }
            dismiss()
            let name = AppModel.backupName(encrypted: isEncrypted), type: UTType = isEncrypted ? .data : .json
            // Der Dateidialog kann erst erscheinen, wenn dieses Blatt geschlossen ist.
            Task {
                try? await Task.sleep(for: .milliseconds(600))
                save(data, type, name)
            }
        }
        isWorking = false
    }
}
