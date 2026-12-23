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
        let rules = TrainingRules(app.profile)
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
                    if sets.isEmpty { Text("In diesem Zeitraum hast du nicht trainiert.").foregroundStyle(Palette.inkSecondary) } else {
                        MuscleSetsChart(rows: Muscle.allCases.filter { ![.wrists, .deepCore].contains($0) || sets[$0] != nil }.sorted { (sets[$0] ?? 0) > (sets[$1] ?? 0) }.map { MuscleSetsChart.Row(muscle: $0, sets: sets[$0] ?? 0, range: rules.weeklySets(for: $0)) })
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
                    Text(app.usesSensor ? "Die letzten 7 Tage vom Bewegungssensor" : "Die letzten 14 Tage aus Apple Health").foregroundStyle(Palette.inkSecondary)
                }
                if app.health.days.isEmpty {
                    if app.health.isLoading { ProgressView().frame(maxWidth: .infinity, minHeight: 120) } else { EmptyHint(title: "Keine Daten", text: app.usesSensor ? "Prüfe in den iPhone-Einstellungen, ob Tonus Bewegung und Fitness lesen darf." : "Prüfe in der Health-App unter Teilen, Apps, ob Tonus lesen darf.") }
                } else {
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

    @ViewBuilder
    private func chart(_ title: LocalizedStringKey, _ unit: LocalizedStringKey, _ tint: Color, _ value: KeyPath<ActivityDay, Double?>, scale: Double = 1, format: @escaping (Double) -> String) -> some View {
        if app.health.days.contains(where: { $0[keyPath: value] != nil }) {
            Block(title) {
                ColumnChart(columns: app.health.days.map { ColumnChart.Column(id: $0.day.value, label: DateText.short($0.day), title: DateText.long($0.day), value: $0[keyPath: value].map { $0 * scale }) }, unit: unit, tint: tint, labelStride: 4, format: format)
            }
        }
    }
}
