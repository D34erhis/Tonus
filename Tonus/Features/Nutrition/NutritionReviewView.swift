import SwiftUI
import TonusCore

/// Durchschnitt über mehrere Tage mit behutsamen Hinweisen, ohne Noten und ohne Kalorienziel.
struct NutritionReviewView: View {
    @Environment(AppModel.self) private var app
    @State private var span = 7
    @State private var days: [NutritionDay] = []
    @State private var sources: [Nutrient: [String]] = [:]

    var body: some View {
        let review = NutritionReview(days: days, profile: app.profile, references: app.nutrition.references)
        ScrollView {
            VStack(alignment: .leading, spacing: Space.block) {
                VStack(alignment: .leading, spacing: 14) {
                    Text("Rückblick").font(.screenTitle)
                    Picker("Zeitraum", selection: $span) {
                        Text("7 Tage").tag(7)
                        Text("14 Tage").tag(14)
                        Text("30 Tage").tag(30)
                    }
                    .pickerStyle(.segmented)
                }
                if review.days.isEmpty {
                    EmptyHint(title: "Noch zu wenig Einträge", text: "Sobald ein Tag mindestens vier Einträge aus zwei Mahlzeiten hat, zählt er für den Durchschnitt.")
                } else {
                    Block("Im Schnitt pro Tag", accessory: { Text(review.days.count == 1 ? "1 vollständiger Tag" : "\(review.days.count) vollständige Tage") }) {
                        VStack(alignment: .leading, spacing: 16) {
                            MacroBar(profile: review.averages)
                            if app.settings.showsEnergy, let kcal = review.averages[.kcal] { Text(Nutrient.kcal.format(kcal)).font(.figureMedium) }
                        }
                    }
                    if !review.notes.isEmpty {
                        Block("Hinweise") { VStack(alignment: .leading, spacing: 12) { ForEach(review.notes, id: \.self) { Text($0).fixedSize(horizontal: false, vertical: true) } } }
                    }
                    insights(review)
                    trends
                }
                Text(unhyphenated: "Die Hinweise ersetzen keine Ernährungsberatung. Mit Essen verbundene Sorgen besprichst du am besten mit einer Ärztin, einem Arzt oder jemandem, dem du vertraust.")
                    .font(.footnote).foregroundStyle(Palette.inkSecondary)
            }
            .padding(Space.page)
        }
        .page()
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: span) {
            days = app.nutrition.days(from: app.today.adding(days: -(span - 1)), to: app.today)
            await app.nutrition.prepareCatalog()
            let low = NutritionReview(days: days, profile: app.profile, references: app.nutrition.references).low
            guard let catalog = app.nutrition.catalog else { return }
            sources = Dictionary(uniqueKeysWithValues: low.map { ($0.nutrient, catalog.sources(of: $0.nutrient, limit: 4).map(\.shortName)) })
        }
    }

    @ViewBuilder
    private func insights(_ review: NutritionReview) -> some View {
        if !review.low.isEmpty {
            Block("Davon darf es mehr sein") {
                VStack(alignment: .leading, spacing: 20) {
                    ForEach(review.low.prefix(5)) { insight in
                        VStack(alignment: .leading, spacing: 8) {
                            NutrientRow(nutrient: insight.nutrient, amount: insight.average, reference: insight.reference)
                            if let foods = sources[insight.nutrient], !foods.isEmpty { Text("Steckt zum Beispiel in: \(Fmt.list(foods))").font(.subheadline).fixedSize(horizontal: false, vertical: true) }
                        }
                    }
                    Text(unhyphenated: "Berücksichtigt sind nur Nährstoffe, zu denen genug Angaben vorliegen.").font(.footnote).foregroundStyle(Palette.inkSecondary)
                }
            }
        } else if review.days.count >= 3 {
            Block("Nährstoffe") { Text(unhyphenated: "Bei den Nährstoffen mit genügend Angaben fällt im Schnitt nichts auf.") }
        }
    }

    @ViewBuilder
    private var trends: some View {
        let stride = span > 14 ? 7 : (span > 7 ? 3 : 1)
        Block("Eiweiß pro Tag") {
            ColumnChart(columns: columns { $0.entryCount > 0 ? $0.total.amount(.protein) : nil }, unit: "Gramm", labelStride: stride) { Fmt.number($0, digits: 0) + " g" }
        }
        Block("Trinken pro Tag") {
            ColumnChart(columns: columns { $0.drinks > 0 ? $0.drinks / 1000 : nil }, unit: "Liter", tint: Palette.blue, labelStride: stride) { Fmt.number($0, digits: 2) + " l" }
        }
    }

    private func columns(_ value: (NutritionDay) -> Double?) -> [ColumnChart.Column] {
        days.map { ColumnChart.Column(id: $0.day.value, label: span > 7 ? DateText.short($0.day) : DateText.shortWeekday($0.day), title: DateText.long($0.day), value: value($0)) }
    }
}
