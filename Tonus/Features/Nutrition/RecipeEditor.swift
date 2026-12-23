import SwiftUI
import TonusCore

/// Rezept aus Zutaten. Die Nährwerte ergeben sich aus den Mengen.
struct RecipeEditor: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State var recipe: Recipe
    @State private var showsSearch = false

    private var isValid: Bool { !recipe.name.trimmingCharacters(in: .whitespaces).isEmpty && !recipe.ingredients.isEmpty }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name des Rezepts", text: $recipe.name)
                    Stepper("\(Fmt.number(recipe.servings)) Portionen", value: $recipe.servings, in: 1 ... 30, step: 1)
                }
                .listRowBackground(Palette.surface)
                Section {
                    ForEach($recipe.ingredients) { $ingredient in
                        HStack {
                            Text(ingredient.food.name)
                            Spacer()
                            NumberField(placeholder: "0", value: Binding(get: { ingredient.amount }, set: { ingredient.amount = $0 ?? 0 }), digits: 0).frame(width: 70)
                            Text(ingredient.food.unit).foregroundStyle(Palette.inkSecondary)
                        }
                    }
                    .onDelete { recipe.ingredients.remove(atOffsets: $0) }
                    Button("Zutat hinzufügen", systemImage: "plus") { showsSearch = true }
                } header: { Text("Zutaten") }
                    .listRowBackground(Palette.surface)
                if !recipe.ingredients.isEmpty {
                    Section("Eine Portion") {
                        VStack(alignment: .leading, spacing: 14) {
                            MacroBar(profile: recipe.total.scaled(by: 1 / max(1, recipe.servings)), capacity: 170, height: 70)
                            if app.settings.showsEnergy { Text(Nutrient.kcal.format(recipe.total.amount(.kcal) / max(1, recipe.servings))).font(.figureSmall) }
                        }
                        .padding(.vertical, 6)
                    }
                    .listRowBackground(Palette.surface)
                    Section {
                        HStack {
                            Text("Fertig gekocht")
                            Spacer()
                            NumberField(placeholder: Fmt.number(recipe.rawWeight, digits: 0), value: $recipe.cookedWeight, digits: 0).frame(width: 80)
                            Text("g").foregroundStyle(Palette.inkSecondary)
                        }
                    } footer: { Text("Freiwillig: Gewicht im Topf nach dem Kochen. So stimmen die Werte auch, wenn Wasser verdampft oder dazukommt.") }
                        .listRowBackground(Palette.surface)
                }
                Section("Zubereitung") { TextField("Freiwillig", text: Binding(get: { recipe.steps ?? "" }, set: { recipe.steps = $0.isEmpty ? nil : $0 }), axis: .vertical).lineLimit(3 ... 12) }
                    .listRowBackground(Palette.surface)
            }
            .tint(Palette.ink)
            .scrollContentBackground(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .page()
            .navigationTitle("Rezept")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Sichern") {
                        recipe.name = recipe.name.trimmingCharacters(in: .whitespaces)
                        app.nutrition.save(recipe)
                        dismiss()
                    }
                    .disabled(!isValid)
                }
            }
            .sheet(isPresented: $showsSearch) {
                FoodBrowser(title: String(localized: "Zutat"), confirmTitle: "Hinzufügen") { pick in
                    recipe.ingredients.append(RecipeIngredient(food: pick.food, amount: pick.amount))
                    showsSearch = false
                }
            }
        }
    }
}
