import SwiftUI
import TonusCore

/// Ein Vorschlag aus dem Foto. Die Spanne hängt an der Menge und wächst oder schrumpft mit ihr.
struct PhotoCandidate: Identifiable {
    let id = UUID()
    var food: FoodItem
    var amount: Double
    var isOn = true
    /// Sicherheit der Erkennung (0 bis 1); nil bei selbst ergänzten oder wiedererkannten Lebensmitteln.
    var confidence: Double?
    /// Andere Sorten und Zubereitungen, die auf dem Foto ähnlich aussehen.
    var variants: [FoodItem] = []
    /// Untere und obere Grenze als Anteil der Menge.
    private let spread: ClosedRange<Double>

    var low: Double { (amount * spread.lowerBound).rounded() }
    var high: Double { (amount * spread.upperBound).rounded() }

    init(food: FoodItem, amount: Double, low: Double? = nil, high: Double? = nil, isOn: Bool = true, confidence: Double? = nil, variants: [FoodItem] = []) {
        self.food = food; self.amount = amount; self.isOn = isOn; self.confidence = confidence; self.variants = variants
        let base = max(amount, 1)
        spread = min(1, (low ?? amount) / base) ... max(1, (high ?? amount) / base)
    }

    mutating func scale(by factor: Double) { amount = (amount * factor).rounded() }

    /// Ohne Spanne, wenn die Menge selbst gewogen oder eingegeben wurde.
    var entry: DiaryEntry {
        let isRange = high > low
        return DiaryEntry(day: .today(), mealID: "", food: food, amount: amount, amountLow: isRange ? low : nil, amountHigh: isRange ? high : nil)
    }
}

enum PortionSize: Double, CaseIterable, Identifiable {
    case small = 0.7, normal = 1, large = 1.4

    var id: Double { rawValue }
    var title: LocalizedStringKey {
        switch self {
        case .small: "Klein"
        case .normal: "Normal"
        case .large: "Groß"
        }
    }
}

/// Fett, Soßen und Beilagen, die ein Foto selten zeigt, mit üblicher Menge und Spanne in Gramm.
private struct HiddenExtra: Identifiable {
    let title: String
    let code: String
    let grams: (low: Double, usual: Double, high: Double)
    var id: String { code }

    static let all = [
        HiddenExtra(title: String(localized: "Öl"), code: "Q180000", grams: (5, 10, 20)),
        HiddenExtra(title: String(localized: "Butter"), code: "Q630000", grams: (5, 10, 20)),
        HiddenExtra(title: String(localized: "Bratensoße"), code: "R910032", grams: (40, 80, 120)),
        HiddenExtra(title: String(localized: "Tomatensoße"), code: "X321163", grams: (50, 100, 150)),
        HiddenExtra(title: String(localized: "Dressing"), code: "X357340", grams: (15, 30, 50)),
        HiddenExtra(title: String(localized: "Mayonnaise"), code: "Q991000", grams: (10, 20, 40)),
        HiddenExtra(title: String(localized: "Ketchup"), code: "R141100", grams: (10, 20, 40)),
        HiddenExtra(title: String(localized: "Parmesan"), code: "M306400", grams: (5, 10, 20)),
    ]
}

/// Liste der erkannten Lebensmittel zum Prüfen und Korrigieren.
struct PhotoSuggestions: View {
    @Environment(AppModel.self) private var app
    @Binding var candidates: [PhotoCandidate]
    /// Von einer früheren Mahlzeit übernommen.
    var wasRemembered = false
    let addMore: () -> Void
    @State private var size = PortionSize.normal

    var body: some View {
        VStack(alignment: .leading, spacing: 28) {
            VStack(alignment: .leading, spacing: 8) {
                Text(headline).font(.blockTitle).accessibilityAddTraits(.isHeader)
                Text(unhyphenated: candidates.isEmpty ? "Such das Lebensmittel einfach selbst heraus." : "Schätzung aus dem Bild. Passe an, was nicht stimmt.").foregroundStyle(Palette.inkSecondary)
            }
            if !candidates.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Portion").font(.subheadline).foregroundStyle(Palette.inkSecondary)
                    Picker("Portion", selection: $size) { ForEach(PortionSize.allCases) { Text($0.title).tag($0) } }.pickerStyle(.segmented)
                }
                VStack(spacing: 0) {
                    ForEach($candidates) { $candidate in
                        CandidateRow(candidate: $candidate)
                        Hairline()
                    }
                }
                extras
            }
            Button("Lebensmittel ergänzen", systemImage: "plus", action: addMore).buttonStyle(.secondary)
            if app.settings.showsEnergy, let range { Text(unhyphenated: "Zusammen etwa \(Fmt.number(range.lowerBound, digits: 0)) bis \(Fmt.number(range.upperBound, digits: 0)) kcal").foregroundStyle(Palette.inkSecondary) }
        }
        .onChange(of: size) { old, new in for i in candidates.indices { candidates[i].scale(by: new.rawValue / old.rawValue) } }
    }

    private var headline: LocalizedStringKey {
        if candidates.isEmpty { return "Nichts sicher erkannt" }
        return wasRemembered ? "Sieht aus wie eine frühere Mahlzeit" : "Das könnte dabei sein"
    }

    private var range: ClosedRange<Double>? {
        let chosen = candidates.filter(\.isOn)
        guard !chosen.isEmpty else { return nil }
        func energy(_ amount: KeyPath<PhotoCandidate, Double>) -> Double { chosen.reduce(0) { $0 + $1.food.nutrients(for: $1[keyPath: amount]).amount(.kcal) } }
        // Auf Zehner gerundet, damit die Schätzung nicht genauer aussieht, als sie ist.
        let low = (energy(\.low) / 10).rounded(.down) * 10, high = (energy(\.high) / 10).rounded(.up) * 10
        return low ... max(low, high)
    }

    @ViewBuilder
    private var extras: some View {
        let present = Set(candidates.map(\.food.id))
        let open = HiddenExtra.all.filter { extra in app.nutrition.food(code: extra.code).map { !present.contains($0.id) } ?? false }
        if !open.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text("Oft nicht zu sehen").font(.system(.body, weight: .semibold))
                FlowLayout(spacing: 8) {
                    ForEach(open) { extra in
                        Chip(title: extra.title, symbol: "plus", isOn: false) { add(extra) }
                    }
                }
            }
        }
    }

    private func add(_ extra: HiddenExtra) {
        guard let food = app.nutrition.food(code: extra.code) else { return }
        withAnimation(.snappy) { candidates.append(PhotoCandidate(food: food, amount: extra.grams.usual, low: extra.grams.low, high: extra.grams.high)) }
    }
}

private struct CandidateRow: View {
    @Binding var candidate: PhotoCandidate

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button {
                Haptics.tap()
                candidate.isOn.toggle()
            } label: {
                HStack(spacing: 14) {
                    CheckMark(isOn: candidate.isOn)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(candidate.food.name).font(.system(.body, weight: .medium)).foregroundStyle(Palette.ink).multilineTextAlignment(.leading)
                        if let confidence = candidate.confidence { Text(confidence >= 0.6 ? "ziemlich sicher" : (confidence >= 0.3 ? "wahrscheinlich" : "unsicher")).font(.footnote).foregroundStyle(Palette.inkSecondary) }
                    }
                    Spacer()
                    Text("\(Fmt.number(candidate.amount, digits: 0)) \(candidate.food.unit)").font(.figureSmall)
                }
            }
            .buttonStyle(.row)
            .accessibilityAddTraits(candidate.isOn ? .isSelected : [])
            if candidate.isOn {
                Slider(value: Binding(get: { candidate.amount }, set: { candidate.amount = $0 }), in: 5 ... max(600, candidate.amount), step: 5)
                    .tint(Palette.inkSecondary)
                    .accessibilityLabel("Menge \(candidate.food.name)")
                    .accessibilityValue("\(Fmt.number(candidate.amount, digits: 0)) \(candidate.food.unit)")
                HStack(alignment: .firstTextBaseline) {
                    if candidate.high > candidate.low {
                        Text("Vermutlich \(Fmt.number(candidate.low, digits: 0)) bis \(Fmt.number(candidate.high, digits: 0)) \(candidate.food.unit)").foregroundStyle(Palette.inkSecondary)
                    }
                    Spacer(minLength: 8)
                    if !candidate.variants.isEmpty { variants }
                }
                .font(.footnote)
            }
        }
        .padding(.vertical, 12)
    }

    /// Bolognese oder Tomatensoße, gekocht oder gebraten: Das Foto zeigt es nicht immer, die Nährwerte unterscheiden sich deutlich.
    private var variants: some View {
        Menu {
            ForEach(candidate.variants) { food in
                Button(food.name) {
                    let old = candidate.food
                    candidate.variants = [old] + candidate.variants.filter { $0.id != food.id }
                    candidate.food = food
                }
            }
        } label: {
            Label("Genauer wählen", systemImage: "arrow.triangle.2.circlepath").font(.system(.footnote, weight: .medium)).foregroundStyle(Palette.ink).frame(minHeight: 32)
        }
        .accessibilityLabel("\(candidate.food.name) genauer wählen")
    }
}
