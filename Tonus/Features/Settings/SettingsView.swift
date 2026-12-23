import SwiftUI
import TonusCore

struct SettingsView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    NavigationLink { ProfileView() } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(app.profile.name.isEmpty ? String(localized: "Dein Profil") : app.profile.name).font(.blockTitle)
                            Text(profileSummary).font(.subheadline).foregroundStyle(Palette.inkSecondary)
                        }
                        .padding(.vertical, 6)
                    }
                    .accessibilityIdentifier("settings.profile")
                }
                .listRowBackground(Palette.surface)
                Section {
                    NavigationLink { TrainingSettingsView() } label: { Label("Training", systemImage: "dumbbell") }
                    NavigationLink { NutritionSettingsView() } label: { Label("Ernährung", systemImage: "fork.knife") }
                    NavigationLink { HealthSettingsView() } label: { Label("Apple Health", systemImage: "heart") }
                    Picker(selection: Binding(get: { app.settings.appearance }, set: { new in app.updateSettings { $0.appearance = new } })) {
                        ForEach(Appearance.allCases) { Text($0.title).tag($0) }
                    } label: { Label("Darstellung", systemImage: "circle.lefthalf.filled") }
                }
                .listRowBackground(Palette.surface)
                Section {
                    NavigationLink { DataSettingsView() } label: { Label("Datenschutz und Daten", systemImage: "lock") }.accessibilityIdentifier("settings.data")
                    NavigationLink { CoachInfoView() } label: { Label("So rechnet der Coach", systemImage: "function") }
                    NavigationLink { SourcesView() } label: { Label("Quellen und Lizenzen", systemImage: "text.book.closed") }
                } footer: { SectionNote("Tonus \(Self.version)") }
                    .listRowBackground(Palette.surface)
            }
            .labelStyle(SettingsLabelStyle())
            .scrollContentBackground(.hidden)
            .page()
            .tint(Palette.ink)
            .navigationTitle("Einstellungen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fertig") { dismiss() } } }
        }
        .preferredColorScheme(app.settings.appearance.scheme)
    }

    private var profileSummary: String {
        let profile = app.profile
        return [profile.ageYears.map { String(localized: "\($0) Jahre") }, profile.level.title, Count.daysPerWeek(profile.daysPerWeek)].compactMap { $0 }.joined(separator: ", ")
    }

    static var version: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0" }
}

private struct SettingsLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 14) {
            configuration.icon.foregroundStyle(Palette.ink).frame(width: 26)
            configuration.title.foregroundStyle(Palette.ink)
        }
    }
}

/// Einheitlicher Rahmen für Unterseiten der Einstellungen.
struct SettingsPage<Content: View>: View {
    let title: LocalizedStringKey
    @ViewBuilder var content: Content

    var body: some View {
        Form { content.listRowBackground(Palette.surface) }
            .scrollContentBackground(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .page()
            .tint(Palette.ink)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
    }
}

/// Alle Profilangaben auf einer Seite. Änderungen gelten sofort.
struct ProfileView: View {
    @Environment(AppModel.self) private var app
    @State private var draft = UserProfile()
    @State private var isLoaded = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.block + 8) {
                Block("Über dich") { BodyDataForm(profile: $draft) }
                Block("Erfahrung") { LevelForm(profile: $draft) }
                Block("Trainingsarten") { StyleForm(profile: $draft) }
                Block("Zeit") { ScheduleForm(profile: $draft) }
                Block("Ausrüstung") { EquipmentPicker(equipment: $draft.equipment) }
                Block("Rücksicht") { LimitationsForm(profile: $draft) }
                Text(unhyphenated: "Ein bestehender Plan bleibt, wie er ist. Erstelle einen neuen, wenn er zu geänderten Angaben passen soll.").font(.footnote).foregroundStyle(Palette.inkSecondary)
            }
            .padding(Space.page)
        }
        .page()
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle("Profil")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            guard !isLoaded else { return }
            draft = app.profile
            isLoaded = true
        }
        .onChange(of: draft) { _, new in if isLoaded { app.updateProfile { $0 = new } } }
    }
}
