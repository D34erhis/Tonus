import SwiftUI
import TonusCore

struct TrainingSettingsView: View {
    @Environment(AppModel.self) private var app
    @State private var showsDenied = false

    private func bind<Value>(_ path: WritableKeyPath<AppSettings, Value>) -> Binding<Value> {
        Binding(get: { app.settings[keyPath: path] }, set: { new in app.updateSettings { $0[keyPath: path] = new } })
    }

    private static let plates: [Double] = [25, 20, 15, 10, 5, 2.5, 1.25, 1, 0.5]

    var body: some View {
        SettingsPage(title: "Training") {
            Section {
                Toggle("Pause automatisch starten", isOn: bind(\.autoRest)).tint(Palette.green)
                Toggle("Ton am Ende der Pause", isOn: Binding(get: { app.settings.restSound }, set: { isOn in
                    app.updateSettings { $0.restSound = isOn }
                    if isOn { Task { _ = await NotificationService.requestPermission() } }
                })).tint(Palette.green)
                Toggle("Bildschirm anlassen", isOn: bind(\.keepAwake)).tint(Palette.green)
                Toggle("Vorher nach der Tagesform fragen", isOn: bind(\.asksReadiness)).tint(Palette.green)
            } header: { Text("Während des Trainings") }
            Section {
                Toggle("Gegenspieler ergänzen", isOn: bind(\.balancesPlan)).tint(Palette.green)
            } header: { Text("Planung") } footer: { SectionNote("Wählst du nur Brust, kommt zum Beispiel eine Ruderübung dazu, damit die Belastung ausgewogen bleibt.") }
            Section {
                ReminderRow(showsDenied: $showsDenied)
            } header: { Text("Erinnerung") } footer: { SectionNote("An den Trainingstagen deines Plans.") }
            Section {
                step("Langhantel", \.barbellStep, [1, 2, 2.5, 5])
                step("Kurzhantel", \.dumbbellStep, [0.5, 1, 2, 2.5])
                step("Maschine und Kabel", \.machineStep, [1.25, 2.5, 5, 10])
            } header: { Text("Kleinste Steigerung") } footer: { SectionNote("Danach richtet sich der Coach, wenn er mehr Gewicht vorschlägt.") }
            Section {
                Picker("Gewicht der Stange", selection: bind(\.barWeight)) { ForEach([7.5, 10, 15, 20, 25], id: \.self) { Text(Fmt.kg($0)).tag($0) } }
                VStack(alignment: .leading, spacing: 10) {
                    Text("Vorhandene Scheiben")
                    FlowLayout {
                        ForEach(Self.plates, id: \.self) { plate in
                            let isOn = app.settings.plates.contains(plate)
                            Chip(title: Fmt.number(plate, digits: 2), isOn: isOn) {
                                app.updateSettings { if isOn { $0.plates.removeAll { $0 == plate } } else { $0.plates = ($0.plates + [plate]).sorted(by: >) } }
                            }
                        }
                    }
                }
                .padding(.vertical, 6)
            } header: { Text("Langhantel") }
        }
        .alert("Mitteilungen sind ausgeschaltet", isPresented: $showsDenied) {
            Button("Einstellungen öffnen") { if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) } }
            Button("OK", role: .cancel) {}
        } message: { Text(unhyphenated: "Erlaube Mitteilungen für Tonus in den iPhone-Einstellungen.") }
    }

    private func step(_ title: LocalizedStringKey, _ path: WritableKeyPath<AppSettings, Double>, _ options: [Double]) -> some View {
        Picker(title, selection: bind(path)) { ForEach(options, id: \.self) { Text(Fmt.kg($0)).tag($0) } }
    }
}

private struct ReminderRow: View {
    @Environment(AppModel.self) private var app
    @Binding var showsDenied: Bool

    var body: some View {
        Toggle("An Trainingstage erinnern", isOn: Binding(get: { app.settings.reminderMinute != nil }, set: { isOn in
            guard isOn else { app.updateSettings { $0.reminderMinute = nil }; return }
            Task {
                if await NotificationService.requestPermission() { app.updateSettings { $0.reminderMinute = 17 * 60 } } else { showsDenied = true }
            }
        })).tint(Palette.green)
        if let minute = app.settings.reminderMinute {
            DatePicker("Uhrzeit", selection: Binding(
                get: { Calendar.tonus.date(bySettingHour: minute / 60, minute: minute % 60, second: 0, of: Date()) ?? Date() },
                set: { new in
                    let parts = Calendar.tonus.dateComponents([.hour, .minute], from: new)
                    app.updateSettings { $0.reminderMinute = (parts.hour ?? 17) * 60 + (parts.minute ?? 0) }
                }
            ), displayedComponents: .hourAndMinute)
        }
    }
}
