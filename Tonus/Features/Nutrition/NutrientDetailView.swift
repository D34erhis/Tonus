import SwiftUI
import TonusCore

/// Alle Nährstoffe eines Tages neben den Referenzwerten.
struct NutrientDetailView: View {
    @Environment(AppModel.self) private var app
    let day: DayKey

    var body: some View {
        let summary = app.nutrition.days(from: day, to: day).first ?? NutritionDay(day: day, entries: [])
        ScrollView {
            VStack(alignment: .leading, spacing: Space.block) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Nährstoffe").font(.screenTitle)
                    Text(DateText.long(day)).foregroundStyle(Palette.inkSecondary)
                }
                if summary.entryCount == 0 {
                    EmptyHint(title: "Nichts eingetragen", text: "Trage Mahlzeiten ein, dann siehst du hier Vitamine, Mineralstoffe und mehr.")
                } else {
                    ForEach(NutrientSection.allCases.filter { $0 != .energy || app.settings.showsEnergy }) { section in
                        let nutrients = section.nutrients.filter { summary.total[$0] != nil }
                        let rows = VStack(spacing: 14) {
                            ForEach(nutrients) { NutrientRow(nutrient: $0, amount: summary.total.amount($0), coverage: summary.coverage(of: $0), reference: app.nutrition.references.value(for: $0, profile: app.profile)) }
                        }
                        if section == .energy { rows } else if !nutrients.isEmpty { Block(verbatim: section.title) { rows } }
                    }
                }
                VStack(alignment: .leading, spacing: 8) {
                    Text(unhyphenated: "Referenzwerte der Deutschen und Österreichischen Gesellschaft für Ernährung, passend zu deinem Alter. Beim Eiweiß zählen auch Gewicht und Größe. Die Werte gelten für Gruppen gesunder Menschen und sind kein persönlicher Bedarf. Ein einzelner Tag darüber oder darunter bedeutet nichts.")
                    Text(unhyphenated: "Der dunklere Abschnitt einer Leiste beginnt beim Referenzwert. Bei Salz endet er dort.")
                    Text(unhyphenated: "Bei vielen Produkten fehlen Angaben zu Vitaminen und Mineralstoffen. Dann steht hier weniger, als du wirklich gegessen hast.")
                }
                .font(.footnote).foregroundStyle(Palette.inkSecondary)
            }
            .padding(Space.page)
        }
        .page()
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct NutrientRow: View {
    let nutrient: Nutrient
    let amount: Double
    var coverage = 1.0
    let reference: ReferenceValue?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(nutrient.title)
                Spacer()
                Text(nutrient.format(amount)).font(.system(.body, weight: .semibold)).monospacedDigit()
            }
            if let reference {
                Meter(share: amount / max(scale(reference), 0.0001), tint: Palette.ink, height: 5, band: band(reference))
                HStack {
                    Text(referenceText(reference))
                    Spacer()
                    if coverage < 0.75 { Text("Angaben zu \(Fmt.number(coverage * 100, digits: 0)) % der Einträge") }
                }
                .font(.footnote).foregroundStyle(Palette.inkSecondary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// Der Referenzwert liegt bei zwei Dritteln der Leiste, darüber bleibt Platz.
    private func scale(_ reference: ReferenceValue) -> Double { max(reference.high ?? 0, reference.low) * 1.5 }

    private func band(_ reference: ReferenceValue) -> ClosedRange<Double> {
        let scale = max(scale(reference), 0.0001)
        switch reference.kind {
        case .upperGuide: return 0 ... reference.low / scale
        case .recommended, .range: return reference.low / scale ... max(reference.low / scale + 0.02, (reference.high ?? reference.low * 1.5) / scale)
        }
    }

    private func referenceText(_ reference: ReferenceValue) -> String {
        switch reference.kind {
        case .upperGuide: String(localized: "Orientierung: im Schnitt höchstens \(nutrient.format(reference.low))")
        case .range: String(localized: "Orientierung: \(nutrient.format(reference.low)) bis \(nutrient.format(reference.high ?? reference.low))")
        case .recommended:
            if let high = reference.high { String(localized: "Orientierung: \(nutrient.format(reference.low)), mit Krafttraining bis \(nutrient.format(high))") } else { String(localized: "Orientierung: \(nutrient.format(reference.low))") }
        }
    }
}
