import SwiftUI
import TonusCore

/// Eigene Lebensmittel, Rezepte und Vorlagen verwalten.
struct MyFoodsView: View {
    private enum Tab: String, CaseIterable, Identifiable {
        case foods, recipes, templates
        var id: String { rawValue }
        var title: String {
            switch self {
            case .foods: String(localized: "Lebensmittel")
            case .recipes: String(localized: "Rezepte")
            case .templates: String(localized: "Vorlagen")
            }
        }
    }

    @Environment(AppModel.self) private var app
    @State private var tab = Tab.foods
    @State private var food: CustomFood?
    @State private var recipe: Recipe?

    private var nutrition: NutritionStore { app.nutrition }

    var body: some View {
        List {
            Picker("Bereich", selection: $tab) { ForEach(Tab.allCases) { Text($0.title).tag($0) } }
                .pickerStyle(.segmented)
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            switch tab {
            case .foods: foods
            case .recipes: recipes
            case .templates: templates
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .page()
        .navigationTitle("Meine Lebensmittel")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if tab != .templates {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(tab == .foods ? "Lebensmittel anlegen" : "Rezept anlegen", systemImage: "plus") { if tab == .foods { food = CustomFood() } else { recipe = Recipe() } }
                }
            }
        }
        .sheet(item: $food) { CustomFoodEditor(food: $0) { _ in } }
        .sheet(item: $recipe) { RecipeEditor(recipe: $0) }
    }

    @ViewBuilder
    private var foods: some View {
        if nutrition.customFoods.isEmpty {
            EmptyHint(title: "Noch keine eigenen Lebensmittel", text: "Lege an, was in der Suche fehlt, zum Beispiel vom Bäcker um die Ecke.", actionTitle: "Lebensmittel anlegen") { food = CustomFood() }.listRowBackground(Palette.surface)
        } else {
            Section {
                ForEach(nutrition.customFoods) { item in
                    Button { food = item } label: { FoodRow(food: item.item, showsEnergy: app.settings.showsEnergy) }.buttonStyle(.row).listRowBackground(Palette.surface)
                }
                .onDelete { offsets in offsets.map { nutrition.customFoods[$0] }.forEach { nutrition.delete($0) } }
            } footer: { Text("Frühere Einträge im Tagebuch bleiben beim Löschen erhalten.") }
        }
    }

    @ViewBuilder
    private var recipes: some View {
        if nutrition.recipes.isEmpty {
            EmptyHint(title: "Noch keine Rezepte", text: "Sammle Zutaten einmal und trage später nur noch Portionen ein.", actionTitle: "Rezept anlegen") { recipe = Recipe() }.listRowBackground(Palette.surface)
        } else {
            Section {
                ForEach(nutrition.recipes) { item in
                    Button { recipe = item } label: { LinkRow(title: item.name, detail: String(localized: "\(item.ingredients.count) Zutaten, \(Fmt.number(item.servings)) Portionen"), symbol: "book.closed") }.buttonStyle(.row).listRowBackground(Palette.surface)
                }
                .onDelete { offsets in offsets.map { nutrition.recipes[$0] }.forEach { nutrition.delete($0) } }
            }
        }
    }

    @ViewBuilder
    private var templates: some View {
        if nutrition.templates.isEmpty {
            EmptyHint(title: "Noch keine Vorlagen", text: "Sichere eine eingetragene Mahlzeit über das Menü neben ihrem Namen.").listRowBackground(Palette.surface)
        } else {
            Section {
                ForEach(nutrition.templates) { item in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.name)
                        Text(item.items.map(\.food.name).joined(separator: ", ")).font(.footnote).foregroundStyle(Palette.inkSecondary)
                    }
                    .listRowBackground(Palette.surface)
                }
                .onDelete { offsets in offsets.map { nutrition.templates[$0] }.forEach { nutrition.delete($0) } }
            }
        }
    }
}
