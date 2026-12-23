import SwiftUI
import TonusCore

/// Sätze je Muskel im gewählten Zeitraum, umgerechnet auf eine Woche.
struct MuscleBalanceView: View {
    @Environment(AppModel.self) private var app
    @State private var weeks = 1

    var body: some View {
        let total = app.stats.setsPerMuscle(from: app.today.adding(days: -(weeks * 7 - 1)), to: app.today)
        let sets = total.mapValues { $0 / Double(weeks) }
        let most = max(sets.values.max() ?? 1, 1)
        let volume = app.stats.volume(from: app.today.adding(days: -(weeks * 7 - 1)), to: app.today).mapValues { $0 / Double(weeks) }
        ScrollView {
            VStack(alignment: .leading, spacing: Space.block) {
                VStack(alignment: .leading, spacing: 14) {
                    Text("Muskeln im Gleichgewicht").font(.screenTitle).fixedSize(horizontal: false, vertical: true)
                    Picker("Zeitraum", selection: $weeks) {
                        Text("7 Tage").tag(1)
                        Text("4 Wochen").tag(4)
                        Text("12 Wochen").tag(12)
                    }
                    .pickerStyle(.segmented)
                }
                BodyMapThumbnail(showsFibers: true) { muscle in sets[muscle].flatMap { $0 >= 0.25 ? Palette.red.opacity(0.3 + 0.7 * $0 / most) : nil } }
                    .frame(height: 320).frame(maxWidth: .infinity)
                Block("Sätze pro Woche") {
                    if sets.isEmpty { Text(unhyphenated: "In diesem Zeitraum hast du nicht trainiert.").foregroundStyle(Palette.inkSecondary) } else {
                        MuscleSetsChart(sets: volume, rules: TrainingRules(app.profile), includesEmpty: true, limit: 30)
                    }
                }
            }
            .padding(Space.page)
        }
        .page()
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct RecordsView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        let records = app.stats.latestRecords(limit: 200)
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                Text("Bestleistungen").font(.screenTitle).padding(.bottom, 16)
                if records.isEmpty { EmptyHint(title: "Noch keine Bestleistungen", text: "Sobald du eine Übung zweimal gemacht hast, taucht hier dein bester Satz auf.") }
                ForEach(records) { record in
                    RecordRow(record: record)
                    Hairline()
                }
            }
            .padding(Space.page)
        }
        .page()
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Verlauf der Werte aus Apple Health.
struct ActivityHistoryView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.block) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Aktivität und Schlaf").font(.screenTitle)
                    Text(unhyphenated: app.usesSensor ? "Die letzten 7 Tage vom Bewegungssensor" : "Die letzten 14 Tage aus Apple Health").foregroundStyle(Palette.inkSecondary)
                }
                if app.health.days.isEmpty {
                    if app.health.isLoading { ProgressView().frame(maxWidth: .infinity, minHeight: 120) } else { EmptyHint(title: "Keine Daten", text: app.usesSensor ? "Prüfe in den iPhone-Einstellungen, ob Tonus Bewegung und Fitness lesen darf." : "Prüfe in der Health-App unter Teilen, Apps, ob Tonus lesen darf.") }
                } else {
                    level
                    chart("Schritte", "Schritte pro Tag", Palette.green, \.steps) { Fmt.number($0, digits: 0) }
                    chart("Gehen", "Kilometer pro Tag", Palette.green, \.walking, scale: 0.001) { Fmt.number($0) + " km" }
                    chart("Laufen", "Kilometer pro Tag, aus Lauftrainings", Palette.green, \.running, scale: 0.001) { Fmt.number($0) + " km" }
                    chart("Aktive Minuten", "Minuten pro Tag", Palette.green, \.exerciseMinutes) { Fmt.number($0, digits: 0) + " Min." }
                    chart("Schlaf", "Stunden pro Nacht", Palette.blue, \.sleepHours) { Fmt.number($0) + " Std." }
                    chart("Ruhepuls", "Schläge pro Minute", Palette.blue, \.restingHeartRate) { Fmt.number($0, digits: 0) }
                    if app.settings.showsEnergy {
                        chart("Aktive Energie", "Kilokalorien pro Tag, Schätzung von iPhone und Apple Watch", Palette.yellow, \.activeEnergy) { "etwa " + Fmt.number($0, digits: 0) + " kcal" }
                    }
                }
            }
            .padding(Space.page)
        }
        .page()
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .task { await app.refreshActivity() }
        .refreshable { await app.refreshActivity() }
    }

    /// Einordnung über alle vollständigen Tage. Schrittgrenzen gibt es nur für Erwachsene.
    @ViewBuilder
    private var level: some View {
        let days = app.health.days.filter { $0.day < app.today }
        let steps = average(days.compactMap(\.steps)), minutes = average(days.compactMap(\.exerciseMinutes))
        if steps != nil || minutes != nil {
            Block("Einordnung") {
                VStack(alignment: .leading, spacing: 10) {
                    if !app.profile.isMinor, let level = ActivityLevel.classify(dailySteps: steps, weeklyMinutes: minutes.map { $0 * 7 }) {
                        Text("Zuletzt \(level.title)").font(.system(.body, weight: .semibold))
                    }
                    Text(summary(steps, minutes)).fixedSize(horizontal: false, vertical: true)
                    Text(ActivityLevel.recommendation(age: app.profile.ageYears)).font(.footnote).foregroundStyle(Palette.inkSecondary).fixedSize(horizontal: false, vertical: true)
                    Text(unhyphenated: "Grobe Einordnung. Liegt das iPhone zu Hause, fehlen Schritte.").font(.footnote).foregroundStyle(Palette.inkSecondary)
                }
            }
        }
    }

    private func average(_ values: [Double]) -> Double? { values.count < 3 ? nil : values.reduce(0, +) / Double(values.count) }

    private func summary(_ steps: Double?, _ minutes: Double?) -> String {
        switch (steps, minutes) {
        case let (steps?, minutes?): String(localized: "Im Schnitt etwa \(Fmt.number((steps / 100).rounded() * 100, digits: 0)) Schritte und \(Fmt.number(minutes, digits: 0)) aktive Minuten am Tag.")
        case let (steps?, nil): String(localized: "Im Schnitt etwa \(Fmt.number((steps / 100).rounded() * 100, digits: 0)) Schritte am Tag.")
        case let (nil, minutes?): String(localized: "Im Schnitt etwa \(Fmt.number(minutes, digits: 0)) aktive Minuten am Tag.")
        case (nil, nil): ""
        }
    }

    @ViewBuilder
    private func chart(_ title: LocalizedStringKey, _ unit: LocalizedStringKey, _ tint: Color, _ value: KeyPath<ActivityDay, Double?>, scale: Double = 1, format: @escaping (Double) -> String) -> some View {
        if app.health.days.contains(where: { $0[keyPath: value] != nil }) {
            Block(title) {
                ColumnChart(columns: app.health.days.map { ColumnChart.Column(id: $0.day.value, label: DateText.short($0.day), title: DateText.long($0.day), value: $0[keyPath: value].map { $0 * scale }) }, unit: unit, tint: tint, labelStride: 4, format: format)
            }
        }
    }
}
