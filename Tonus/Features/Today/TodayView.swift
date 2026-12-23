import SwiftUI
import TonusCore

/// Startbildschirm: der heutige Tag aus echten Daten, frei anordenbar.
struct TodayView: View {
    @Environment(AppModel.self) private var app
    @State private var showsSettings = false
    @State private var showsArrange = false
    @State private var showsBuilder = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.block) {
                    header
                    ForEach(app.settings.visibleCards) { card in
                        switch card {
                        case .session: SessionCard { showsBuilder = true }
                        case .week: WeekCard()
                        case .coach: CoachCard()
                        case .nutrition: NutritionCard()
                        case .activity: ActivityCard()
                        case .recovery: RecoveryCard()
                        case .progress: ProgressCard()
                        }
                    }
                    Button("Übersicht anpassen", systemImage: "slider.horizontal.3") { showsArrange = true }
                        .buttonStyle(.secondaryCompact)
                        .font(.subheadline)
                        .frame(maxWidth: .infinity)
                }
                .padding(.horizontal, Space.page)
                .padding(.bottom, 32)
            }
            .page()
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Route.self) { RouteView(route: $0) }
            .refreshable {
                app.refresh()
                await app.syncNow(silently: true)
            }
            .sheet(isPresented: $showsSettings) { SettingsView() }
            .sheet(isPresented: $showsArrange) { DashboardEditor() }
            .sheet(isPresented: $showsBuilder) { PlanBuilderView() }
        }
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                Text(DateText.long(app.today)).font(.subheadline).foregroundStyle(Palette.inkSecondary)
                Text(greeting).font(.screenTitle).fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
            }
            Spacer(minLength: 12)
            Button { showsSettings = true } label: {
                Group {
                    if let initial = app.profile.name.trimmingCharacters(in: .whitespaces).first {
                        Text(String(initial).uppercased()).font(.figureSmall)
                    } else {
                        Image(systemName: "person.fill")
                    }
                }
                .frame(width: 44, height: 44)
                .background(Palette.control, in: .circle)
                .foregroundStyle(Palette.ink)
            }
            .accessibilityLabel("Profil und Einstellungen")
            .accessibilityIdentifier("today.settings")
        }
        .padding(.top, 12)
    }

    private var greeting: String {
        let hour = Calendar.tonus.component(.hour, from: Date())
        let base = switch hour {
        case 5 ..< 11: String(localized: "Guten Morgen")
        case 11 ..< 18: String(localized: "Hallo")
        default: String(localized: "Guten Abend")
        }
        let name = app.profile.name.trimmingCharacters(in: .whitespaces)
        return name.isEmpty ? base : "\(base), \(name)"
    }
}

/// Reihenfolge und Sichtbarkeit der Bereiche auf dem Startbildschirm.
private struct DashboardEditor: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(app.settings.cards) { card in
                        Toggle(card.title, isOn: Binding(
                            get: { !app.settings.hiddenCards.contains(card) },
                            set: { isOn in app.updateSettings { if isOn { $0.hiddenCards.remove(card) } else { $0.hiddenCards.insert(card) } } }
                        ))
                        .tint(Palette.green)
                    }
                    .onMove { source, target in app.updateSettings { $0.cards.move(fromOffsets: source, toOffset: target) } }
                } footer: { Text("Zum Umsortieren an den Griffen ziehen.") }
                    .listRowBackground(Palette.surface)
            }
            .environment(\.editMode, .constant(.active))
            .scrollContentBackground(.hidden)
            .page()
            .navigationTitle("Übersicht anpassen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fertig") { dismiss() } } }
        }
    }
}
