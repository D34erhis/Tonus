import SwiftUI
import TonusCore

/// Hauptkarte: Was steht heute im Training an?
struct SessionCard: View {
    @Environment(AppModel.self) private var app
    let createPlan: () -> Void
    @State private var showsReadiness = false

    var body: some View {
        Group {
            if let active = app.active {
                running(active)
            } else if let plan = app.activePlan, let session = app.nextSession {
                if app.trainedToday, let last = app.workouts.last { done(last, next: session) } else if app.nextTrainingDay == app.today { today(session, plan) } else { rest(session, plan) }
            } else {
                noPlan
            }
        }
        .panel(radius: 28, padding: 20)
        .sheet(isPresented: $showsReadiness) {
            if let plan = app.activePlan, let session = app.nextSession { ReadinessSheet(session: session, planID: plan.id) }
        }
    }

    private func running(_ workout: ActiveWorkout) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Training läuft").foregroundStyle(Palette.inkSecondary)
                FittingTitle(workout.log.title, size: 28)
                Text("\(Count.setsDone(workout.doneSets, of: workout.totalSets)), begonnen um \(DateText.time(workout.log.startedAt)) Uhr").font(.subheadline).foregroundStyle(Palette.inkSecondary)
            }
            Button("Fortsetzen") { app.showsWorkout = true }.buttonStyle(.primary)
        }
    }

    private func today(_ session: PlannedSession, _ plan: TrainingPlan) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            NavigationLink(value: Route.session(plan: plan.id, session: session.id)) {
                VStack(alignment: .leading, spacing: 14) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Heute dran").foregroundStyle(Palette.inkSecondary)
                        FittingTitle(session.name, size: 28).foregroundStyle(Palette.ink)
                    }
                    SessionFacts(session: session)
                }
            }
            .buttonStyle(.row)
            Button("Training starten") { start(session, plan) }.buttonStyle(.primary).accessibilityIdentifier("today.start")
        }
    }

    private func done(_ workout: WorkoutLog, next: PlannedSession) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            NavigationLink(value: Route.workout(workout.id)) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Heute geschafft").foregroundStyle(Palette.inkSecondary)
                        FittingTitle(workout.title, size: 28).foregroundStyle(Palette.ink)
                        Text(Fmt.minutes(workout.minutes) + ", " + Count.sets(workout.workSetCount)).font(.subheadline).foregroundStyle(Palette.inkSecondary)
                    }
                    Spacer()
                    CheckMark(isOn: true)
                }
            }
            .buttonStyle(.row)
            Hairline()
            Text(nextText(next)).font(.subheadline).foregroundStyle(Palette.inkSecondary)
        }
    }

    private func rest(_ session: PlannedSession, _ plan: TrainingPlan) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Heute ist Pause").font(.heroTitle)
                Text(unhyphenated: "In der Pause passen sich Muskeln an. \(nextText(session))").foregroundStyle(Palette.inkSecondary).fixedSize(horizontal: false, vertical: true)
            }
            NavigationLink("Einheit ansehen", value: Route.session(plan: plan.id, session: session.id)).buttonStyle(.secondary)
        }
    }

    private var noPlan: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Womit willst du anfangen?").font(.heroTitle)
                Text(unhyphenated: "Ein Wochenplan gibt dir die Richtung vor. Oder du wählst einfach Muskeln für heute.").foregroundStyle(Palette.inkSecondary)
            }
            Button("Wochenplan erstellen", action: createPlan).buttonStyle(.primary)
            NavigationLink("Muskeln auswählen", value: Route.muscles()).buttonStyle(.secondary)
        }
    }

    private func nextText(_ session: PlannedSession) -> String {
        guard let day = app.nextTrainingDay else { return String(localized: "Als Nächstes: \(session.name)") }
        return String(localized: "Als Nächstes: \(session.name), \(DateText.relative(day, today: app.today)).")
    }

    private func start(_ session: PlannedSession, _ plan: TrainingPlan) {
        if app.settings.asksReadiness { showsReadiness = true } else { app.start(session, planID: plan.id) }
    }
}

struct WeekCard: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        let week = app.stats.weeks(1, until: app.today).last
        let goal = app.activePlan?.weekdays.count ?? app.profile.daysPerWeek
        Block("Diese Woche", accessory: { Text("\(week?.sessions ?? 0) von \(goal)").monospacedDigit() }) { WeekBar(days: days) }
    }

    private var days: [WeekBar.Day] {
        let start = app.today.startOfWeek()
        let logs = Dictionary(grouping: app.workouts.filter { $0.day >= start }, by: \.day)
        let sets = logs.mapValues { $0.reduce(0) { $0 + $1.workSetCount } }
        let most = Double(max(1, sets.values.max() ?? 1))
        return (0 ..< 7).map { offset in
            let day = start.adding(days: offset)
            let state: WeekBar.Day.State = if let count = sets[day] { .trained(Double(count) / most) } else if day >= app.today, app.activePlan?.weekdays.contains(offset + 1) == true { .planned } else { .free }
            return WeekBar.Day(number: offset + 1, state: state, isToday: day == app.today)
        }
    }
}

/// Wichtigster Vorschlag des Coaches. Ohne Anlass bleibt die Karte weg.
struct CoachCard: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        if let suggestion = app.suggestions.first {
            Block("Vom Coach") {
                VStack(alignment: .leading, spacing: 14) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(suggestion.title).font(.system(.body, weight: .semibold))
                        Text(suggestion.text).foregroundStyle(Palette.inkSecondary).fixedSize(horizontal: false, vertical: true)
                    }
                    HStack(spacing: 8) {
                        if let title = suggestion.actionTitle {
                            if case let .openMusclePicker(muscle) = suggestion.action {
                                NavigationLink(title, value: Route.muscles([muscle])).buttonStyle(.secondaryCompact)
                            } else {
                                Button(title) { withAnimation(.snappy) { app.apply(suggestion) } }.buttonStyle(.secondaryCompact)
                            }
                        }
                        Button("Nicht jetzt") { withAnimation(.snappy) { app.dismiss(suggestion) } }
                            .font(.subheadline).foregroundStyle(Palette.inkSecondary).frame(minHeight: 44).padding(.horizontal, 8)
                    }
                }
            }
        }
    }
}

struct NutritionCard: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        let day = app.nutrition.todaySummary
        Block("Ernährung heute", accessory: {
            if app.settings.showsEnergy, day.entryCount > 0 { Text(Nutrient.kcal.format(day.total.amount(.kcal))).monospacedDigit() }
        }) {
            Button { app.nutrition.show(app.today); app.tab = .nutrition } label: {
                if day.entryCount > 0 {
                    MacroBar(profile: day.total)
                } else {
                    HStack(spacing: 14) {
                        Image(systemName: "fork.knife").font(.title3)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Noch nichts eingetragen").foregroundStyle(Palette.ink)
                            Text("Suche, Barcode oder Foto").font(.footnote).foregroundStyle(Palette.inkSecondary)
                        }
                        Spacer()
                        Image(systemName: "plus").font(.system(.body, weight: .semibold))
                    }
                    .foregroundStyle(Palette.ink)
                    .panel(radius: 18, padding: 16)
                }
            }
            .buttonStyle(.row)
        }
    }
}

struct ActivityCard: View {
    @Environment(AppModel.self) private var app
    @State private var isConnecting = false
    /// Apple Health ließ sich nicht verbinden; der Bewegungssensor wird angeboten.
    @State private var offersSensor = false

    var body: some View {
        Block("Aktivität und Schlaf", accessory: { if app.showsActivity { NavigationLink("Verlauf", value: Route.activity) } }) {
            if app.showsActivity { values } else if offersSensor || !app.health.isAvailable { sensor } else { connect }
        }
    }

    @ViewBuilder
    private var values: some View {
        let today = app.health.today
        let distance = today.flatMap { day in day.walking.map { $0 + (day.running ?? 0) } }
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top) {
                Figure(value: today?.steps.map { Fmt.number($0, digits: 0) } ?? "–", label: "Schritte")
                Figure(value: distance.map { Fmt.number($0 / 1000) + " km" } ?? "–", label: "Strecke")
            }
            if !app.usesSensor {
                HStack(alignment: .top) {
                    Figure(value: today?.exerciseMinutes.map { Fmt.number($0, digits: 0) + " Min." } ?? "–", label: "Aktive Minuten")
                    Figure(value: today?.sleepHours.map { Fmt.number($0) + " Std." } ?? "–", label: "Schlaf")
                }
                if today?.steps == nil, today?.sleepHours == nil {
                    Text(unhyphenated: app.health.lastError == nil ? "Für heute liegen noch keine Daten vor. Freigaben findest du in der Health-App unter Teilen, Apps." : "Apple Health ist gerade nicht erreichbar.")
                        .font(.footnote).foregroundStyle(Palette.inkSecondary)
                }
            }
        }
    }

    private var connect: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(unhyphenated: "Zeigt Schritte, Strecke, aktive Minuten und Schlaf aus Apple Health. Der Coach berücksichtigt den Schlaf bei deiner Tagesform. Alles bleibt auf dem iPhone.")
                .foregroundStyle(Palette.inkSecondary).fixedSize(horizontal: false, vertical: true)
            Button(isConnecting ? "Verbinde …" : "Mit Apple Health verbinden") {
                run { if await !app.connectHealth(writing: false) { offersSensor = true } }
            }
            .buttonStyle(.secondaryCompact)
            .disabled(isConnecting)
        }
    }

    private var sensor: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(unhyphenated: StepSensor.isAvailable ? "Apple Health ist in dieser Installation nicht freigeschaltet. Schritte und Strecke kann Tonus stattdessen vom Bewegungssensor des iPhones lesen." : "Apple Health ist in dieser Installation nicht freigeschaltet.")
                .foregroundStyle(Palette.inkSecondary).fixedSize(horizontal: false, vertical: true)
            if StepSensor.isAvailable {
                Button("Bewegungssensor verwenden") { run { await app.connectSensor() } }.buttonStyle(.secondaryCompact).disabled(isConnecting)
            }
        }
    }

    private func run(_ work: @escaping () async -> Void) {
        isConnecting = true
        Task {
            await work()
            isConnecting = false
        }
    }
}

enum HealthText {
    static var unavailable: String { String(localized: "Diese Installation hat keine Berechtigung für Apple Health. Das passiert, wenn die App mit einem Werkzeug signiert wurde, das HealthKit nicht unterstützt. Über Xcode installiert funktioniert es, auch mit kostenloser Apple-ID.") }
}

struct RecoveryCard: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        if !app.workouts.isEmpty {
            let states = Dictionary(uniqueKeysWithValues: Muscle.allCases.map { ($0, app.coach.recovery(of: $0)) })
            let busy = Muscle.allCases.filter { states[$0] != .fresh }
            Block("Erholung") {
                HStack(alignment: .center, spacing: 18) {
                    BodyMapThumbnail { states[$0] == .fresh ? nil : states[$0]?.tint }.frame(height: 180)
                    VStack(alignment: .leading, spacing: 10) {
                        if busy.isEmpty {
                            Text(unhyphenated: "Alle Muskeln sind voraussichtlich bereit.")
                        } else {
                            let loaded = busy.filter { states[$0] == .loaded }, recovering = busy.filter { states[$0] == .recovering }
                            if !loaded.isEmpty { group(.loaded, loaded) }
                            if !recovering.isEmpty { group(.recovering, recovering) }
                        }
                        Text(unhyphenated: "Grobe Schätzung aus deinem Protokoll, keine Messung.").font(.caption).foregroundStyle(Palette.inkTertiary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
    }

    private func group(_ state: RecoveryState, _ muscles: [Muscle]) -> some View {
        let spans = muscles.compactMap { app.coach.daysUntilFresh($0) }
        let longest = spans.map(\.upperBound).max()
        return VStack(alignment: .leading, spacing: 2) {
            RecoveryTag(state: state)
            Text(muscles.summary).font(.subheadline).fixedSize(horizontal: false, vertical: true)
            if let longest { Text(longest == 1 ? "etwa noch 1 Tag" : "etwa noch bis zu \(longest) Tage").font(.footnote).foregroundStyle(Palette.inkSecondary) }
        }
    }
}

struct ProgressCard: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        if app.workouts.count >= 2 {
            let goal = app.activePlan?.weekdays.count ?? app.profile.daysPerWeek
            let streak = app.stats.weekStreak(goal: max(1, goal - 1), until: app.today)
            let record = app.stats.latestRecords(limit: 1).first
            Block("Fortschritt", accessory: { Button("Ansehen") { app.tab = .progress } }) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(alignment: .top) {
                        Figure(value: "\(app.stats.totalSessions)", label: "Trainings insgesamt")
                        Figure(value: "\(streak)", label: streak == 1 ? "Woche in Folge" : "Wochen in Folge")
                    }
                    if let record, let exercise = app.library[record.exerciseID] {
                        NavigationLink(value: Route.exerciseProgress(exercise.id)) {
                            LinkRow(title: exercise.name, detail: String(localized: "Bestleistung vom \(DateText.short(record.day))"), value: record.text)
                        }
                        .buttonStyle(.row)
                    }
                }
            }
        }
    }
}
