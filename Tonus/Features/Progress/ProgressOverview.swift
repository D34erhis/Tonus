import SwiftUI
import TonusCore

/// Reiter „Fortschritt“: Regelmäßigkeit, Umfang, Übungen und Bestleistungen.
struct ProgressOverview: View {
    private enum Metric: String, CaseIterable, Identifiable {
        case sessions, minutes, sets, volume
        var id: String { rawValue }
        var title: String {
            switch self {
            case .sessions: String(localized: "Einheiten")
            case .minutes: String(localized: "Minuten")
            case .sets: String(localized: "Sätze")
            case .volume: String(localized: "Last")
            }
        }
    }

    @Environment(AppModel.self) private var app
    @State private var metric = Metric.sessions

    private var goal: Int { app.activePlan?.weekdays.count ?? app.profile.daysPerWeek }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.block) {
                    TabTitle("Fortschritt")
                    if app.workouts.isEmpty {
                        EmptyHint(title: "Hier entsteht dein Verlauf", text: "Nach den ersten Trainings siehst du Regelmäßigkeit, Bestleistungen und wie sich jede Übung entwickelt.", actionTitle: "Zum Training") { app.tab = .training }
                            .panel()
                    } else {
                        regularity
                        weeks
                        exercises
                        records
                        muscles
                    }
                    more
                }
                .padding(.horizontal, Space.page)
                .padding(.top, 12)
                .padding(.bottom, 32)
            }
            .rootPage("Fortschritt")
            .navigationDestination(for: Route.self) { RouteView(route: $0) }
        }
    }

    // MARK: Regelmäßigkeit

    private var regularity: some View {
        let streak = app.stats.weekStreak(goal: max(1, goal - 1), until: app.today)
        return VStack(alignment: .leading, spacing: 18) {
            ConsistencyGrid(workouts: app.workouts, today: app.today)
            HStack(alignment: .top) {
                Figure(value: "\(app.stats.totalSessions)", label: "Trainings insgesamt")
                Figure(value: "\(streak)", label: streak == 1 ? "Woche in Folge" : "Wochen in Folge")
            }
            HStack(alignment: .top) {
                if let share = app.stats.consistency(goal: goal, until: app.today) { Figure(value: Fmt.number(share * 100, digits: 0) + " %", label: "der geplanten Einheiten geschafft") }
                if let rest = app.stats.averageRestDays(until: app.today) { Figure(value: Fmt.number(rest), label: "Pausentage zwischen Trainings") }
            }
        }
    }

    // MARK: Wochen

    private var weeks: some View {
        let weeks = app.stats.weeks(12, until: app.today)
        return Block("Wochen im Vergleich") {
            VStack(alignment: .leading, spacing: 16) {
                Picker("Wert", selection: $metric) { ForEach(Metric.allCases) { Text($0.title).tag($0) } }.pickerStyle(.segmented)
                ColumnChart(
                    columns: weeks.map { week in ColumnChart.Column(id: week.start.value, label: DateText.short(week.start), title: String(localized: "Woche ab \(DateText.short(week.start))"), value: value(week)) },
                    unit: unit, guide: metric == .sessions ? (Double(goal), String(localized: "geplant")) : nil, labelStride: 3, format: format)
            }
        }
    }

    private func value(_ week: WeekSummary) -> Double {
        switch metric {
        case .sessions: Double(week.sessions)
        case .minutes: Double(week.minutes)
        case .sets: Double(week.sets)
        case .volume: week.volume
        }
    }

    private var unit: LocalizedStringKey {
        switch metric {
        case .sessions: "Einheiten pro Woche"
        case .minutes: "Trainingsminuten pro Woche"
        case .sets: "Arbeitssätze pro Woche"
        case .volume: "Bewegte Last pro Woche in kg"
        }
    }

    private func format(_ value: Double) -> String {
        switch metric {
        case .sessions: Count.sessions(Int(value))
        case .minutes: Fmt.minutes(Int(value))
        case .sets: Count.sets(Int(value))
        case .volume: Fmt.number(value, digits: 0) + " kg"
        }
    }

    // MARK: Übungen

    @ViewBuilder
    private var exercises: some View {
        let tracked = app.stats.trackedExercises().filter { $0.exercise.type != .mobility }
        if !tracked.isEmpty {
            Block("Deine Übungen") {
                VStack(spacing: 0) {
                    ForEach(tracked.prefix(8), id: \.exercise.id) { item in
                        NavigationLink(value: Route.exerciseProgress(item.exercise.id)) { ExerciseTrendRow(exercise: item.exercise, sessions: item.sessions) }.buttonStyle(.row)
                        if item.exercise.id != tracked.prefix(8).last?.exercise.id { Hairline() }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var records: some View {
        let latest = app.stats.latestRecords(limit: 4)
        if !latest.isEmpty {
            Block("Bestleistungen", accessory: { NavigationLink("Alle", value: Route.records) }) {
                VStack(spacing: 0) {
                    ForEach(latest) { record in
                        RecordRow(record: record)
                        if record.id != latest.last?.id { Hairline() }
                    }
                }
            }
        }
    }

    private var muscles: some View {
        let sets = app.stats.setsPerMuscle(from: app.today.adding(days: -6), to: app.today)
        let most = max(sets.values.max() ?? 1, 1)
        return Block("Trainierte Muskeln", accessory: { NavigationLink("Ansehen", value: Route.muscleBalance) }) {
            HStack(alignment: .center, spacing: 18) {
                BodyMapThumbnail(showsFibers: true) { muscle in sets[muscle].flatMap { $0 >= 0.5 ? Palette.red.opacity(0.3 + 0.7 * $0 / most) : nil } }.frame(height: 200)
                VStack(alignment: .leading, spacing: 8) {
                    let top = sets.sorted { ($1.value, $0.key.rawValue) < ($0.value, $1.key.rawValue) }.prefix(4)
                    if top.isEmpty { Text(unhyphenated: "In den letzten 7 Tagen hast du nicht trainiert.").foregroundStyle(Palette.inkSecondary) }
                    ForEach(Array(top), id: \.key) { muscle, count in
                        HStack {
                            Text(muscle.title).font(.subheadline).lineLimit(1).minimumScaleFactor(0.8)
                            Spacer()
                            Text(Fmt.number(count)).font(.system(.subheadline, weight: .semibold)).monospacedDigit()
                        }
                    }
                    if !top.isEmpty { Text(unhyphenated: "Sätze der letzten 7 Tage, Hilfsmuskeln zählen halb").font(.caption).foregroundStyle(Palette.inkTertiary) }
                }
            }
        }
    }

    private var more: some View {
        Block("Mehr Verläufe") {
            VStack(spacing: 0) {
                if app.showsActivity {
                    NavigationLink(value: Route.activity) { LinkRow(title: String(localized: "Aktivität und Schlaf"), symbol: "figure.walk") }
                    Hairline()
                }
                NavigationLink(value: Route.nutritionReview) { LinkRow(title: String(localized: "Ernährung"), symbol: "fork.knife") }
                Hairline()
                NavigationLink(value: Route.history) { LinkRow(title: String(localized: "Alle Trainings"), symbol: "clock.arrow.circlepath") }
            }
            .buttonStyle(.row)
        }
    }
}

struct RecordRow: View {
    @Environment(AppModel.self) private var app
    let record: PersonalRecord

    var body: some View {
        NavigationLink(value: Route.exerciseProgress(record.exerciseID)) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(app.library[record.exerciseID]?.name ?? record.exerciseID).foregroundStyle(Palette.ink)
                    Text("\(record.kind.title), \(DateText.short(record.day))").font(.footnote).foregroundStyle(Palette.inkSecondary)
                }
                Spacer()
                Text(record.text).font(.figureSmall).foregroundStyle(Palette.ink)
            }
            .padding(.vertical, 10)
        }
        .buttonStyle(.row)
        .accessibilityElement(children: .combine)
    }
}

/// Übung mit kleinem Verlauf und Trend.
private struct ExerciseTrendRow: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dynamicTypeSize) private var typeSize
    let exercise: Exercise
    let sessions: Int

    var body: some View {
        let metric = ProgressStats.metrics(for: exercise).first ?? .reps
        let points = app.stats.series(metric, exerciseID: exercise.id).suffix(12).map(\.value)
        Group {
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 8) {
                    name
                    HStack(spacing: 14) { figures(points, metric); Spacer(minLength: 0) }
                }
            } else {
                HStack(spacing: 14) { name; Spacer(minLength: 8); figures(points, metric) }
            }
        }
        .padding(.vertical, 12)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }

    private var name: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(exercise.name).foregroundStyle(Palette.ink).multilineTextAlignment(.leading)
            Text(trend).font(.footnote).foregroundStyle(Palette.inkSecondary).multilineTextAlignment(.leading)
        }
    }

    @ViewBuilder
    private func figures(_ points: [Double], _ metric: ProgressStats.Metric) -> some View {
        Sparkline(values: points).frame(width: 56, height: 28)
        if let last = points.last { Text(ExerciseProgressView.format(last, metric)).font(.figureSmall).foregroundStyle(Palette.ink).lineLimit(1).fixedSize().frame(minWidth: 68, alignment: .trailing) }
    }

    private var trend: String {
        guard let weekly = app.coach.exercises[exercise.id]?.weeklyTrend else { return Count.sessions(sessions) }
        let percent = weekly * 100
        if abs(percent) < 0.3 { return String(localized: "gleichbleibend") }
        return percent > 0 ? String(localized: "etwa +\(Fmt.number(percent)) % pro Woche") : String(localized: "etwa −\(Fmt.number(-percent)) % pro Woche")
    }
}

struct Sparkline: View {
    let values: [Double]
    var tint: Color = Palette.red

    var body: some View {
        Canvas { context, size in
            guard values.count > 1, let low = values.min(), let high = values.max() else { return }
            let inset: CGFloat = 4
            let span = max(high - low, high * 0.04, 0.001)
            func point(_ i: Int) -> CGPoint {
                CGPoint(x: inset + (size.width - inset * 2) * CGFloat(i) / CGFloat(values.count - 1), y: size.height - inset - (size.height - inset * 2) * CGFloat((values[i] - low) / span))
            }
            var path = Path()
            path.move(to: point(0))
            for i in 1 ..< values.count { path.addLine(to: point(i)) }
            context.stroke(path, with: .color(tint), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
            let end = point(values.count - 1)
            context.fill(Path(ellipseIn: CGRect(x: end.x - 3.5, y: end.y - 3.5, width: 7, height: 7)), with: .color(tint))
        }
        .accessibilityHidden(true)
    }
}

/// Trainingstage der letzten Monate als Raster, eine Spalte je Woche.
struct ConsistencyGrid: View {
    let workouts: [WorkoutLog]
    let today: DayKey
    var weeks = 16

    var body: some View {
        let start = today.startOfWeek().adding(days: -7 * (weeks - 1))
        let sets = Dictionary(workouts.filter { $0.day >= start }.map { ($0.day, $0.workSetCount) }, uniquingKeysWith: +)
        let most = Double(max(1, sets.values.max() ?? 1))
        VStack(alignment: .leading, spacing: 6) {
            Canvas { context, size in
                let gap: CGFloat = 4
                let cell = min((size.width - gap * CGFloat(weeks - 1)) / CGFloat(weeks), (size.height - gap * 6) / 7)
                let step = (size.width - cell) / CGFloat(max(1, weeks - 1))
                for week in 0 ..< weeks {
                    for weekday in 0 ..< 7 {
                        let day = start.adding(days: week * 7 + weekday)
                        guard day <= today else { continue }
                        let rect = CGRect(x: CGFloat(week) * step, y: CGFloat(weekday) * (cell + gap), width: cell, height: cell)
                        let path = Path(roundedRect: rect, cornerRadius: cell * 0.28)
                        if let count = sets[day] { context.fill(path, with: .color(Palette.red.opacity(0.4 + 0.6 * Double(count) / most))) } else { context.fill(path, with: .color(Palette.control)) }
                        // Innen gezeichnet, denn die letzte Spalte endet genau am Rand.
                        if day == today { context.stroke(Path(roundedRect: rect.insetBy(dx: 0.75, dy: 0.75), cornerRadius: cell * 0.25), with: .color(Palette.ink), lineWidth: 1.5) }
                    }
                }
            }
            .frame(height: 150)
            HStack {
                Text(DateText.short(start))
                Spacer()
                Text("heute")
            }
            .font(.caption).foregroundStyle(Palette.inkTertiary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Trainingstage der letzten \(weeks) Wochen")
        .accessibilityValue(sets.count == 1 ? "1 Tag trainiert" : "\(sets.count) Tage trainiert")
    }
}
