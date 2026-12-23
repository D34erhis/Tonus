import SwiftUI
import TonusCore

/// Menge wählen und Nährwerte dazu sehen.
struct FoodAmountView: View {
    @Environment(AppModel.self) private var app
    let food: FoodItem
    let confirmTitle: LocalizedStringKey
    let confirm: (FoodPick) -> Void

    /// Zurzeit gewählte Portion; nil bedeutet Gramm oder Milliliter.
    @State private var portion: Portion?
    @State private var count: Double?
    @State private var showsAll = false

    init(food: FoodItem, confirmTitle: LocalizedStringKey, last: DiaryEntry? = nil, confirm: @escaping (FoodPick) -> Void) {
        self.food = food
        self.confirmTitle = confirmTitle
        self.confirm = confirm
        if let last, let label = last.portionLabel, let known = food.portions.first(where: { $0.label == label }) {
            _portion = State(initialValue: known)
            _count = State(initialValue: last.portionCount ?? 1)
        } else if let last {
            _portion = State(initialValue: nil)
            _count = State(initialValue: last.amount)
        } else {
            _portion = State(initialValue: food.portions.first)
            _count = State(initialValue: food.portions.isEmpty ? 100 : 1)
        }
    }

    private var amount: Double { (count ?? 0) * (portion?.grams ?? 1) }
    private var isFavorite: Bool { app.settings.favoriteFoods.contains { $0.id == food.id } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.block) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(food.name).font(.heroTitle).fixedSize(horizontal: false, vertical: true)
                    if let line = [food.brand, food.detail].compactMap({ $0 }).nonEmpty { Text(line.joined(separator: ", ")).foregroundStyle(Palette.inkSecondary) }
                }
                amountBlock
                VStack(alignment: .leading, spacing: 18) {
                    MacroBar(profile: food.nutrients(for: amount), capacity: 130)
                    if app.settings.showsEnergy { Text(Nutrient.kcal.format(food.nutrients(for: amount).amount(.kcal))).font(.figureMedium).contentTransition(.numericText()) }
                }
                nutrients
                Text("Quelle: \(food.quality.title)").font(.footnote).foregroundStyle(Palette.inkSecondary)
            }
            .padding(Space.page)
        }
        .page()
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(action: toggleFavorite) { Image(systemName: isFavorite ? "star.fill" : "star") }.accessibilityLabel(isFavorite ? "Aus Favoriten entfernen" : "Zu Favoriten")
            }
        }
        .bottomBar {
            Button(confirmTitle) { confirm(FoodPick(food: food, amount: amount, portion: portion, count: portion == nil ? nil : count)) }
                .buttonStyle(.primary)
                .disabled(amount <= 0)
                .accessibilityIdentifier("food.confirm")
        }
    }

    private var amountBlock: some View {
        VStack(alignment: .leading, spacing: 14) {
            ValueStepper(title: portion.map { LocalizedStringKey($0.label) } ?? (food.isLiquid ? "Milliliter" : "Gramm"), value: $count, digits: portion == nil ? 0 : 2, step: portion == nil ? 10 : 0.5, start: portion == nil ? 100 : 1)
            FlowLayout {
                ForEach(food.portions, id: \.self) { item in
                    Chip(title: "\(item.label), \(Fmt.number(item.grams, digits: 0)) \(food.unit)", isOn: portion == item) { portion = item; count = 1 }
                }
                Chip(title: food.isLiquid ? String(localized: "Milliliter") : String(localized: "Gramm"), isOn: portion == nil) {
                    guard portion != nil else { return }
                    count = amount.rounded()
                    portion = nil
                }
            }
            if portion != nil { Text("Zusammen \(Fmt.number(amount, digits: 0)) \(food.unit)").font(.footnote).foregroundStyle(Palette.inkSecondary) }
        }
    }

    @ViewBuilder
    private var nutrients: some View {
        let values = food.nutrients(for: amount)
        let sections = NutrientSection.allCases.filter { section in section != .energy && section.nutrients.contains { values[$0] != nil } }
        VStack(alignment: .leading, spacing: 0) {
            Button { withAnimation(.snappy) { showsAll.toggle() } } label: {
                HStack {
                    Text("Alle Nährstoffe").font(.blockTitle).foregroundStyle(Palette.ink)
                    Spacer()
                    Image(systemName: "chevron.down").rotationEffect(.degrees(showsAll ? 180 : 0)).foregroundStyle(Palette.inkSecondary)
                }
            }
            .buttonStyle(.row)
            if showsAll {
                ForEach(sections) { section in
                    Text(section.title).font(.system(.subheadline, weight: .semibold)).padding(.top, 20).padding(.bottom, 4)
                    ForEach(section.nutrients.filter { values[$0] != nil }) { nutrient in
                        HStack {
                            Text(nutrient.title)
                            Spacer()
                            Text(nutrient.format(values.amount(nutrient))).monospacedDigit().foregroundStyle(Palette.inkSecondary)
                        }
                        .font(.subheadline)
                        .padding(.vertical, 6)
                        .accessibilityElement(children: .combine)
                        Hairline()
                    }
                }
            }
        }
    }

    private func toggleFavorite() {
        Haptics.tap()
        app.updateSettings { if let i = $0.favoriteFoods.firstIndex(where: { $0.id == food.id }) { $0.favoriteFoods.remove(at: i) } else { $0.favoriteFoods.insert(food, at: 0) } }
    }
}

/// Vorhandenen Eintrag ändern, verschieben oder löschen.
struct EntryEditor: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    let entry: DiaryEntry
    @State private var mealID: String

    init(entry: DiaryEntry) {
        self.entry = entry
        _mealID = State(initialValue: entry.mealID)
    }

    var body: some View {
        NavigationStack {
            FoodAmountView(food: entry.food, confirmTitle: "Sichern", last: entry) { pick in
                var changed = entry
                changed.mealID = mealID
                changed.amount = pick.amount
                changed.portionLabel = pick.portion?.label
                changed.portionCount = pick.count
                // Von Hand bestätigte Menge ist keine Schätzung mehr.
                if pick.amount != entry.amount { changed.amountLow = nil; changed.amountHigh = nil }
                app.nutrition.update(changed)
                dismiss()
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Picker("Mahlzeit", selection: $mealID) { ForEach(app.settings.visibleMeals) { Text($0.name).tag($0.id) } }
                        Button("Löschen", systemImage: "trash", role: .destructive) { app.nutrition.delete(entry); dismiss() }
                    } label: { Image(systemName: "ellipsis") }
                    .accessibilityLabel("Mehr")
                }
            }
            .safeAreaInset(edge: .top, spacing: 0) {
                if let low = entry.amountLow, let high = entry.amountHigh {
                    Text("Aus einem Foto geschätzt: \(Fmt.number(low, digits: 0)) bis \(Fmt.number(high, digits: 0)) \(entry.food.unit). Trage die echte Menge ein, wenn du sie kennst.")
                        .font(.footnote).padding(12).frame(maxWidth: .infinity, alignment: .leading).background(Palette.control)
                }
            }
        }
    }
}
