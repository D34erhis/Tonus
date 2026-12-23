import SwiftUI
import TonusCore

struct NutritionSettingsView: View {
    @Environment(AppModel.self) private var app
    @State private var newMeal = ""

    var body: some View {
        SettingsPage(title: "Ernährung") {
            Section {
                Toggle("Kalorien anzeigen", isOn: Binding(get: { app.settings.showsEnergy }, set: { new in app.updateSettings { $0.showsEnergy = new } })).tint(Palette.green)
            } footer: { SectionNote("Tonus gibt keine Kalorienziele vor. Wer die Zahl lieber nicht sehen möchte, schaltet sie hier überall aus.") }
            Section {
                ForEach(app.settings.meals) { meal in
                    HStack(spacing: 12) {
                        Image(systemName: meal.symbol).frame(width: 26)
                        Text(meal.name).foregroundStyle(meal.isHidden ? Palette.inkTertiary : Palette.ink)
                        Spacer()
                        Toggle(meal.name, isOn: Binding(get: { !meal.isHidden }, set: { isOn in change(meal) { $0.isHidden = !isOn } })).labelsHidden().tint(Palette.green)
                    }
                    .deleteDisabled(MealSlot.builtInIDs.contains(meal.id))
                }
                .onMove { source, target in app.updateSettings { $0.meals.move(fromOffsets: source, toOffset: target) } }
                .onDelete { offsets in app.updateSettings { $0.meals.remove(atOffsets: offsets) } }
                HStack {
                    TextField("Eigene Mahlzeit hinzufügen", text: $newMeal).onSubmit(addMeal)
                    Button(action: addMeal) { Image(systemName: "plus.circle.fill").font(.title3) }
                        .disabled(newMeal.trimmingCharacters(in: .whitespaces).isEmpty)
                        .accessibilityLabel("Mahlzeit hinzufügen")
                }
            } header: { Text("Mahlzeiten") } footer: { SectionNote("Zum Umsortieren gedrückt halten und ziehen.") }
            Section {
                Picker("Ein Glas", selection: Binding(get: { app.settings.glassMilliliters }, set: { new in app.updateSettings { $0.glassMilliliters = new } })) {
                    ForEach([150.0, 200, 250, 300, 330, 400, 500], id: \.self) { Text("\(Fmt.number($0, digits: 0)) ml").tag($0) }
                }
            } header: { Text("Trinken") }
            Section {
                Toggle("Online bei Open Food Facts suchen", isOn: Binding(get: { app.settings.onlineProducts == true }, set: { new in app.updateSettings { $0.onlineProducts = new } })).tint(Palette.green)
            } header: { Text("Produkte") } footer: { SectionNote("Nur wenn ein Produkt auf dem iPhone fehlt. Übertragen werden Barcode oder Suchbegriff und wie bei jedem Aufruf deine IP-Adresse, keine Angaben zu dir.") }
        }
    }

    private func change(_ meal: MealSlot, _ work: (inout MealSlot) -> Void) {
        app.updateSettings { if let i = $0.meals.firstIndex(where: { $0.id == meal.id }) { work(&$0.meals[i]) } }
    }

    private func addMeal() {
        let name = newMeal.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return }
        app.updateSettings { $0.meals.append(MealSlot(id: UUID().uuidString, name: name, symbol: "fork.knife")) }
        newMeal = ""
    }
}

struct HealthSettingsView: View {
    @Environment(AppModel.self) private var app
    @State private var isBusy = false

    var body: some View {
        SettingsPage(title: "Apple Health") {
            if app.health.isAvailable {
                Section {
                    Toggle("Aktivität und Schlaf lesen", isOn: Binding(get: { app.local.healthConnected }, set: { isOn in
                        if isOn { connect(writing: app.local.writesWorkouts) } else {
                            app.updateLocal { $0.healthConnected = false }
                            app.health.reset()
                        }
                    })).tint(Palette.green)
                    Toggle("Trainings in Health sichern", isOn: Binding(get: { app.local.writesWorkouts }, set: { isOn in
                        if isOn { connect(writing: true) } else { app.updateLocal { $0.writesWorkouts = false } }
                    })).tint(Palette.green)
                } footer: {
                    SectionNote("Gelesen werden Schritte, Strecke, aktive Minuten, aktive Energie, Puls, Schlaf und Trainings. Tonus speichert diese Werte nicht und gibt sie nicht weiter. Die Freigabe änderst du jederzeit in der Health-App unter Teilen, Apps.")
                }
                .disabled(isBusy)
            } else {
                Section { Text(unhyphenated: "Apple Health ist auf diesem Gerät nicht verfügbar.") }
            }
            if !app.local.healthConnected, StepSensor.isAvailable {
                Section {
                    Toggle("Schritte vom Bewegungssensor", isOn: Binding(get: { app.usesSensor }, set: { isOn in
                        if isOn { Task { await app.connectSensor() } } else {
                            app.updateLocal { $0.usesStepSensor = nil }
                            app.health.reset()
                        }
                    })).tint(Palette.green)
                } header: { Text("Ohne Apple Health") } footer: { SectionNote("Schritte und Strecke der letzten 7 Tage, direkt vom iPhone. Schlaf und Puls gibt es nur über Apple Health.") }
            }
        }
    }

    private func connect(writing: Bool) {
        isBusy = true
        Task {
            if await !app.connectHealth(writing: writing) { app.problem = AppProblem(title: String(localized: "Keine Verbindung zu Apple Health"), message: HealthText.unavailable) }
            isBusy = false
        }
    }
}
