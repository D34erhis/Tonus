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
    let notice: String.LocalizationValue?
    let done: (CustomFood) -> Void

    @State private var showsMore = false
    @State private var portionName = ""
    @State private var portionGrams: Double?

    /// Eingabefelder in der Reihenfolge, in der die Pfeile über der Tastatur springen.
    private enum Field: Hashable { case name, brand, nutrient(Nutrient), portionName, portionGrams }
    @FocusState private var focus: Field?

    private static let main: [Nutrient] = [.kcal, .fat, .satFat, .carbs, .sugar, .fiber, .protein, .salt]
    private static let more = Nutrient.allCases.filter { !main.contains($0) && ![.water, .essentialAminoAcids, .leucine].contains($0) }

    private var name: String { food.name.trimmingCharacters(in: .whitespaces) }
    private var hasValues: Bool { !food.per100.values.isEmpty }
    /// Hinweis, wenn Energie und Hauptnährstoffe deutlich auseinanderliegen.
    private var mismatch: Bool {
        guard let kcal = food.per100[.kcal], food.per100[.fat] != nil, food.per100[.carbs] != nil, food.per100[.protein] != nil else { return false }
        return abs(food.per100.energyFromMacros - kcal) > max(40, kcal * 0.25)
    }

    private func neighbour(_ offset: Int) -> Field? {
        let nutrients = Self.main + (showsMore ? Self.more : [])
        let order: [Field] = [.name, .brand] + nutrients.map { .nutrient($0) } + [.portionName, .portionGrams]
        guard let focus, let i = order.firstIndex(of: focus), order.indices.contains(i + offset) else { return nil }
        return order[i + offset]
    }

    var body: some View { ScrollViewReader { form($0) } }

    private func form(_ proxy: ScrollViewProxy) -> some View {
        Form {
            Section {
                if let notice { Text(unhyphenated: notice).font(.subheadline) }
                TextField("Name", text: $food.name).focused($focus, equals: .name).id(Field.name).accessibilityIdentifier("custom.name")
                TextField("Marke (freiwillig)", text: Binding(get: { food.brand ?? "" }, set: { food.brand = $0.isEmpty ? nil : $0 })).focused($focus, equals: .brand).id(Field.brand)
                Picker("Kategorie", selection: $food.category) { ForEach(FoodCategory.allCases) { Text($0.title).tag($0) } }
                Toggle("Flüssig (Angaben in ml)", isOn: $food.isLiquid).tint(Palette.green)
                if let barcode = food.barcode { LabeledContent("Barcode", value: barcode) }
            }
            .listRowBackground(Palette.surface)
            Section {
                ForEach(Self.main) { row($0) }
                if mismatch { Text("Die Energie passt nicht zu den Nährstoffen. Prüfe bitte, ob alles je 100 \(food.isLiquid ? "ml" : "g") eingetragen ist.").font(.footnote).foregroundStyle(Palette.inkSecondary) }
            } header: { Text("Je 100 \(food.isLiquid ? "ml" : "g")") }
                .listRowBackground(Palette.surface)
            Section { DisclosureGroup("Weitere Nährstoffe", isExpanded: $showsMore) { ForEach(Self.more) { row($0) } } }
                .listRowBackground(Palette.surface)
            Section {
                ForEach(food.portions, id: \.self) { portion in LabeledContent(portion.label, value: "\(Fmt.number(portion.grams, digits: 0)) \(food.isLiquid ? "ml" : "g")") }
                    .onDelete { food.portions.remove(atOffsets: $0) }
                HStack {
                    TextField("z. B. 1 Riegel", text: $portionName).focused($focus, equals: .portionName).id(Field.portionName)
                    NumberField(placeholder: "0", value: $portionGrams, digits: 0, hasDoneKey: false).focused($focus, equals: .portionGrams).id(Field.portionGrams).frame(width: 70)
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
        .submitLabel(.next)
        .onSubmit { move(1, proxy) }
        .toolbar {
            if focus != nil {
                ToolbarItemGroup(placement: .keyboard) {
                    Button("Vorheriges Feld", systemImage: "chevron.up") { move(-1, proxy) }.disabled(neighbour(-1) == nil)
                    Button("Nächstes Feld", systemImage: "chevron.down") { move(1, proxy) }.disabled(neighbour(1) == nil)
                    Spacer()
                    Button("Fertig") { focus = nil }.fontWeight(.semibold)
                }
            }
        }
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

    /// Springt zum Nachbarfeld und rückt es über die Tastatur.
    private func move(_ offset: Int, _ proxy: ScrollViewProxy) {
        guard let next = neighbour(offset) else { focus = nil; return }
        focus = next
        withAnimation(.snappy) { proxy.scrollTo(next, anchor: .center) }
    }

    private var canAddPortion: Bool { !portionName.trimmingCharacters(in: .whitespaces).isEmpty && (portionGrams ?? 0) > 0 }

    private func addPortion() {
        food.portions.append(Portion(portionName.trimmingCharacters(in: .whitespaces), portionGrams ?? 0))
        portionName = ""
        portionGrams = nil
    }

    private func row(_ nutrient: Nutrient) -> some View {
        HStack {
            Text(nutrient.title).foregroundStyle([.satFat, .sugar].contains(nutrient) ? Palette.inkSecondary : Palette.ink)
            Spacer()
            NumberField(placeholder: "–", value: Binding(get: { food.per100[nutrient] }, set: { food.per100[nutrient] = $0 }), digits: nutrient == .kcal ? 0 : 2, hasDoneKey: false).focused($focus, equals: .nutrient(nutrient)).frame(width: 90).accessibilityIdentifier("custom.\(nutrient.rawValue)")
            Text(nutrient.unit.rawValue).foregroundStyle(Palette.inkSecondary).frame(width: 36, alignment: .leading)
        }
        .id(Field.nutrient(nutrient))
    }
}
