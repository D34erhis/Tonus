import SwiftUI
import TonusCore

struct CustomFoodEditor: View {
    @Environment(\.dismiss) private var dismiss
    let food: CustomFood
    let done: (CustomFood) -> Void

    var body: some View {
        NavigationStack {
            CustomFoodForm(food: food, notice: nil) { saved in
                dismiss()
                done(saved)
            }
            .page()
            .navigationTitle("Eigenes Lebensmittel")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } } }
        }
    }
}

/// Eingabe eines eigenen Lebensmittels, z. B. von der Packung.
struct CustomFoodForm: View {
    @Environment(AppModel.self) private var app
    @State var food: CustomFood
    let notice: LocalizedStringKey?
    let done: (CustomFood) -> Void

    @State private var showsMore = false
    @State private var portionName = ""
    @State private var portionGrams: Double?

    private static let main: [Nutrient] = [.kcal, .fat, .satFat, .carbs, .sugar, .fiber, .protein, .salt]
    private static let more = Nutrient.allCases.filter { !main.contains($0) && ![.water, .essentialAminoAcids, .leucine].contains($0) }

    private var name: String { food.name.trimmingCharacters(in: .whitespaces) }
    private var hasValues: Bool { !food.per100.values.isEmpty }
    /// Hinweis, wenn Energie und Hauptnährstoffe deutlich auseinanderliegen.
    private var mismatch: Bool {
        guard let kcal = food.per100[.kcal], food.per100[.fat] != nil, food.per100[.carbs] != nil, food.per100[.protein] != nil else { return false }
        return abs(food.per100.energyFromMacros - kcal) > max(40, kcal * 0.25)
    }

    var body: some View {
        Form {
            Section {
                if let notice { Text(notice).font(.subheadline) }
                TextField("Name", text: $food.name).accessibilityIdentifier("custom.name")
                TextField("Marke (freiwillig)", text: Binding(get: { food.brand ?? "" }, set: { food.brand = $0.isEmpty ? nil : $0 }))
                Picker("Kategorie", selection: $food.category) { ForEach(FoodCategory.allCases) { Text($0.title).tag($0) } }
                Toggle("Flüssig (Angaben in ml)", isOn: $food.isLiquid).tint(Palette.green)
                if let barcode = food.barcode { LabeledContent("Barcode", value: barcode) }
            }
            .listRowBackground(Palette.surface)
            Section {
                ForEach(Self.main) { field($0) }
                if mismatch { Text("Die Energie passt nicht zu den Nährstoffen. Prüfe bitte, ob alles je 100 \(food.isLiquid ? "ml" : "g") eingetragen ist.").font(.footnote).foregroundStyle(Palette.inkSecondary) }
            } header: { Text("Je 100 \(food.isLiquid ? "ml" : "g")") }
                .listRowBackground(Palette.surface)
            Section { DisclosureGroup("Weitere Nährstoffe", isExpanded: $showsMore) { ForEach(Self.more) { field($0) } } }
                .listRowBackground(Palette.surface)
            Section {
                ForEach(food.portions, id: \.self) { portion in LabeledContent(portion.label, value: "\(Fmt.number(portion.grams, digits: 0)) \(food.isLiquid ? "ml" : "g")") }
                    .onDelete { food.portions.remove(atOffsets: $0) }
                HStack {
                    TextField("z. B. 1 Riegel", text: $portionName)
                    NumberField(placeholder: "0", value: $portionGrams, digits: 0).frame(width: 70)
                    Text(food.isLiquid ? "ml" : "g").foregroundStyle(Palette.inkSecondary)
                    Button { addPortion() } label: { Image(systemName: "plus.circle.fill").font(.title3) }
                        .disabled(!canAddPortion)
                        .accessibilityLabel("Portion hinzufügen")
                }
            } header: { Text("Portionen") }
                .listRowBackground(Palette.surface)
        }
        .tint(Palette.ink)
        .scrollContentBackground(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .bottomBar {
            Button("Sichern") {
                if canAddPortion { addPortion() }
                food.name = name
                app.nutrition.save(food)
                done(food)
            }
            .buttonStyle(.primary)
            .disabled(name.isEmpty || !hasValues)
            .accessibilityIdentifier("custom.save")
        }
    }

    private var canAddPortion: Bool { !portionName.trimmingCharacters(in: .whitespaces).isEmpty && (portionGrams ?? 0) > 0 }

    private func addPortion() {
        food.portions.append(Portion(portionName.trimmingCharacters(in: .whitespaces), portionGrams ?? 0))
        portionName = ""
        portionGrams = nil
    }

    private func field(_ nutrient: Nutrient) -> some View {
        HStack {
            Text(nutrient.title).foregroundStyle([.satFat, .sugar].contains(nutrient) ? Palette.inkSecondary : Palette.ink)
            Spacer()
            NumberField(placeholder: "–", value: Binding(get: { food.per100[nutrient] }, set: { food.per100[nutrient] = $0 }), digits: nutrient == .kcal ? 0 : 2).frame(width: 90).accessibilityIdentifier("custom.\(nutrient.rawValue)")
            Text(nutrient.unit.rawValue).foregroundStyle(Palette.inkSecondary).frame(width: 36, alignment: .leading)
        }
    }
}
