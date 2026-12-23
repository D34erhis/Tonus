import SwiftUI
import TonusCore

/// Ziel einer neuen Eintragung.
struct MealTarget: Identifiable, Hashable {
    let mealID: String
    let day: DayKey
    var id: String { mealID + day.description }
}

/// Reiter „Ernährung“: ein Tag im Tagebuch.
struct NutritionView: View {
    @Environment(AppModel.self) private var app
    @State private var target: MealTarget?
    @State private var editing: DiaryEntry?
    @State private var showsCalendar = false
    @State private var templateMeal: MealSlot?
    @State private var templateName = ""

    private var nutrition: NutritionStore { app.nutrition }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.block) {
                    VStack(spacing: 16) {
                        TabTitle("Ernährung")
                        dayBar
                    }
                    overview
                    WaterRow()
                    ForEach(app.settings.visibleMeals) { meal in mealBlock(meal) }
                    links
                }
                .padding(.horizontal, Space.page)
                .padding(.top, 12)
                .padding(.bottom, 32)
            }
            .rootPage("Ernährung")
            .navigationDestination(for: Route.self) { RouteView(route: $0) }
            .sheet(item: $target) { AddFoodSheet(target: $0) }
            .sheet(item: $editing) { entry in EntryEditor(entry: entry) }
            .sheet(isPresented: $showsCalendar) { DayPickerSheet(day: nutrition.day) { nutrition.show($0) } }
            .alert("Als Vorlage sichern", isPresented: Binding(get: { templateMeal != nil }, set: { if !$0 { templateMeal = nil } })) {
                TextField("Name der Vorlage", text: $templateName)
                Button("Abbrechen", role: .cancel) {}
                Button("Sichern", action: saveTemplate)
            }
        }
    }

    // MARK: Tag

    private var dayBar: some View {
        HStack(spacing: 4) {
            Button { nutrition.show(nutrition.day.adding(days: -1)) } label: { Image(systemName: "chevron.left").fontWeight(.semibold).frame(width: 44, height: 44) }
                .accessibilityLabel("Vorheriger Tag")
            Button { showsCalendar = true } label: {
                Text(DateText.relative(nutrition.day, today: app.today)).font(.figureSmall).frame(maxWidth: .infinity, minHeight: 44)
            }
            .accessibilityHint("Öffnet den Kalender")
            Button { nutrition.show(nutrition.day.adding(days: 1)) } label: { Image(systemName: "chevron.right").fontWeight(.semibold).frame(width: 44, height: 44) }
                .disabled(nutrition.day >= app.today)
                .opacity(nutrition.day >= app.today ? 0.3 : 1)
                .accessibilityLabel("Nächster Tag")
        }
        .foregroundStyle(Palette.ink)
        .background(Palette.control, in: .capsule)
    }

    private var overview: some View {
        let summary = nutrition.summary
        return VStack(alignment: .leading, spacing: 18) {
            MacroBar(profile: summary.total, height: 96)
            if app.settings.showsEnergy, summary.entryCount > 0 {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(Nutrient.kcal.format(summary.total.amount(.kcal))).font(.figureMedium).contentTransition(.numericText())
                    if let range = summary.energyRange {
                        Text("geschätzt \(Fmt.number(range.lowerBound, digits: 0)) bis \(Fmt.number(range.upperBound, digits: 0))").font(.footnote).foregroundStyle(Palette.inkSecondary)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    // MARK: Mahlzeiten

    private func mealBlock(_ meal: MealSlot) -> some View {
        let entries = nutrition.entries.filter { $0.mealID == meal.id }
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                Image(systemName: meal.symbol).font(.body).frame(width: 24).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(meal.name).font(.blockTitle).lineLimit(1).minimumScaleFactor(0.6).accessibilityAddTraits(.isHeader)
                    if let total = nutrition.summary.byMeal[meal.id] { Text(mealSummary(total)).font(.footnote).foregroundStyle(Palette.inkSecondary) }
                }
                Spacer()
                mealMenu(meal, entries)
                Button { target = MealTarget(mealID: meal.id, day: nutrition.day) } label: {
                    Image(systemName: "plus").font(.system(.body, weight: .bold)).frame(width: 44, height: 44).background(Palette.ink, in: .circle).foregroundStyle(Palette.onInk)
                }
                .accessibilityLabel("\(meal.name) eintragen")
                .accessibilityIdentifier("meal.add.\(meal.id)")
            }
            ForEach(entries) { entry in
                Button { editing = entry } label: { EntryRow(entry: entry, showsEnergy: app.settings.showsEnergy) }
                    .buttonStyle(.row)
                    .contextMenu {
                        Button("Ändern", systemImage: "pencil") { editing = entry }
                        Button("Löschen", systemImage: "trash", role: .destructive) { withAnimation { nutrition.delete(entry) } }
                    }
                if entry.id != entries.last?.id { Hairline().padding(.leading, 36) }
            }
        }
    }

    private func mealSummary(_ total: NutrientProfile) -> String {
        let protein = Nutrient.protein.format(total.amount(.protein)) + " " + Nutrient.protein.title
        return app.settings.showsEnergy ? "\(Nutrient.kcal.format(total.amount(.kcal))), \(protein)" : protein
    }

    private func mealMenu(_ meal: MealSlot, _ entries: [DiaryEntry]) -> some View {
        Menu {
            Button("Von gestern übernehmen", systemImage: "doc.on.doc") {
                let count = nutrition.copy(mealID: meal.id, from: nutrition.day.adding(days: -1), to: nutrition.day)
                app.show(count == 0 ? String(localized: "Gestern war hier nichts eingetragen") : count == 1 ? String(localized: "1 Eintrag übernommen") : String(localized: "\(count) Einträge übernommen"))
            }
            if !entries.isEmpty { Button("Als Vorlage sichern", systemImage: "bookmark") { templateName = meal.name; templateMeal = meal } }
        } label: { Image(systemName: "ellipsis").frame(width: 40, height: 44).contentShape(.rect) }
        .foregroundStyle(Palette.inkSecondary)
        .accessibilityLabel("Mehr zu \(meal.name)")
    }

    private func saveTemplate() {
        guard let meal = templateMeal else { return }
        let items = nutrition.entries.filter { $0.mealID == meal.id }.map { RecipeIngredient(food: $0.food, amount: $0.amount) }
        let name = templateName.trimmingCharacters(in: .whitespaces)
        nutrition.save(MealTemplate(name: name.isEmpty ? meal.name : name, items: items))
        templateMeal = nil
        app.show(String(localized: "Vorlage gesichert"))
    }

    // MARK: Weiteres

    private var links: some View {
        VStack(spacing: 0) {
            NavigationLink(value: Route.nutrients(nutrition.day)) { LinkRow(title: String(localized: "Alle Nährstoffe"), detail: String(localized: "Vitamine, Mineralstoffe, Fettsäuren"), symbol: "list.bullet.rectangle") }
            Hairline()
            NavigationLink(value: Route.nutritionReview) { LinkRow(title: String(localized: "Rückblick"), detail: String(localized: "Durchschnitt und Hinweise"), symbol: "calendar") }
            Hairline()
            NavigationLink(value: Route.myFoods) { LinkRow(title: String(localized: "Meine Lebensmittel"), detail: String(localized: "Eigene, Rezepte und Vorlagen"), symbol: "tray.full") }
        }
        .buttonStyle(.row)
    }
}

struct EntryRow: View {
    let entry: DiaryEntry
    let showsEnergy: Bool

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.food.name).foregroundStyle(Palette.ink).multilineTextAlignment(.leading).lineLimit(2)
                HStack(spacing: 6) {
                    if let brand = entry.food.brand { Text(brand + ",") }
                    Text(entry.isEstimate ? String(localized: "etwa \(entry.amountText)") : entry.amountText)
                }
                .font(.footnote).foregroundStyle(Palette.inkSecondary).lineLimit(1)
            }
            Spacer(minLength: 8)
            Text(showsEnergy ? Fmt.number(entry.nutrients.amount(.kcal), digits: 0) : Fmt.number(entry.nutrients.amount(.protein), digits: 0) + " g").monospacedDigit().foregroundStyle(Palette.inkSecondary)
        }
        .padding(.leading, 36)
        .padding(.vertical, 8)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

/// Trinkmenge mit schnellem Eintragen.
private struct WaterRow: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        let drinks = app.nutrition.summary.drinks
        let guide = app.nutrition.references.drinks(for: app.profile)
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 12) {
                Image(systemName: "drop").font(.body).frame(width: 24).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text("\(Fmt.number(drinks / 1000, digits: 2)) l getrunken").font(.blockTitle).contentTransition(.numericText())
                    Text("Richtwert: etwa \(Fmt.number(guide / 1000)) l am Tag").font(.footnote).foregroundStyle(Palette.inkSecondary)
                }
                Spacer()
                if !app.nutrition.water.isEmpty {
                    Button { app.nutrition.removeLastWater() } label: { Image(systemName: "arrow.uturn.backward").frame(width: 40, height: 44) }
                        .foregroundStyle(Palette.inkSecondary)
                        .accessibilityLabel("Letztes Wasser entfernen")
                }
                Button { add(app.settings.glassMilliliters) } label: {
                    Image(systemName: "plus").font(.system(.body, weight: .bold)).frame(width: 44, height: 44).background(Palette.blue, in: .circle).foregroundStyle(.white)
                }
                .accessibilityLabel("Glas Wasser, \(Fmt.number(app.settings.glassMilliliters, digits: 0)) Milliliter")
                .accessibilityIdentifier("water.add")
                .contextMenu {
                    ForEach([150.0, 200, 250, 330, 500, 750, 1000], id: \.self) { amount in Button("\(Fmt.number(amount, digits: 0)) ml") { add(amount) } }
                }
            }
            Meter(share: drinks / max(1, guide), tint: Palette.blue, height: 8)
        }
        .animation(.snappy, value: drinks)
    }

    private func add(_ amount: Double) {
        Haptics.tap()
        app.nutrition.addWater(amount)
    }
}

struct DayPickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var date: Date
    let choose: (DayKey) -> Void

    init(day: DayKey, choose: @escaping (DayKey) -> Void) {
        _date = State(initialValue: day.date())
        self.choose = choose
    }

    var body: some View {
        NavigationStack {
            DatePicker("Tag", selection: $date, in: ...Date(), displayedComponents: .date)
                .datePickerStyle(.graphical)
                .environment(\.calendar, .tonus)
                .environment(\.locale, Locale(identifier: "de_DE"))
                .padding(.horizontal, Space.page)
                .frame(maxHeight: .infinity, alignment: .top)
                .page()
                .navigationTitle("Tag wählen")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Heute") { choose(.today()); dismiss() } }
                    ToolbarItem(placement: .confirmationAction) { Button("Fertig") { choose(DayKey(date)); dismiss() } }
                }
        }
        .presentationDetents([.medium, .large])
    }
}
