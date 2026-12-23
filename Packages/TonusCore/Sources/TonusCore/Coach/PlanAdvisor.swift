import Foundation

/// Konkrete Änderung, die der Nutzer mit einem Tipp übernehmen kann.
public enum CoachAction: Hashable, Sendable {
    case swapExercise(from: String, to: String)
    case reduceSets(sessionID: UUID)
    case fewerDays(Int)
    case lighterWeek
    case raiseLevel(TrainingLevel)
    case openMusclePicker(Muscle)
    case logFood
    case none
}

public struct CoachSuggestion: Identifiable, Hashable, Sendable {
    /// Stabil über mehrere Tage, damit verworfene Hinweise nicht sofort wiederkommen.
    public let id: String
    public let title: String
    public let text: String
    public let action: CoachAction
    /// Je höher, desto wichtiger.
    public let weight: Int

    public var actionTitle: String? {
        switch action {
        case .swapExercise: L("Übung tauschen")
        case .reduceSets: L("Einheit kürzen")
        case let .fewerDays(days): String(format: L("Auf %d Tage umstellen"), days)
        case .lighterWeek: L("Leichte Woche planen")
        case .raiseLevel: L("Level anheben")
        case .openMusclePicker: L("Muskeln auswählen")
        case .logFood: L("Essen eintragen")
        case .none: nil
        }
    }
}

/// Leitet aus Protokoll und Plan Vorschläge ab. Jede Regel nennt ihren Grund.
public struct PlanAdvisor: Sendable {
    let library: ExerciseLibrary
    let profile: UserProfile
    let settings: AppSettings
    let model: CoachModel

    public init(library: ExerciseLibrary, profile: UserProfile, settings: AppSettings, model: CoachModel) {
        self.library = library; self.profile = profile; self.settings = settings; self.model = model
    }

    public func suggestions(plan: TrainingPlan?, workouts: [WorkoutLog], today: DayKey = .today()) -> [CoachSuggestion] {
        var result: [CoachSuggestion] = []
        let finished = workouts.filter(\.isFinished).sorted { $0.startedAt < $1.startedAt }
        if let plan {
            let ids = Set(plan.sessions.flatMap { $0.exercises.map(\.exerciseID) })
            for id in ids.sorted() { result += exerciseSuggestions(id, today: today) }
            result += planSuggestions(plan, finished: finished, today: today)
        }
        result += generalSuggestions(finished, today: today)
        return result
            .filter { suggestion in settings.dismissed[suggestion.id].map { $0.days(until: today) >= 14 } ?? true }
            .sorted { ($1.weight, $0.id) < ($0.weight, $1.id) }
    }

    // MARK: Einzelne Übungen

    private func exerciseSuggestions(_ id: String, today: DayKey) -> [CoachSuggestion] {
        guard let exercise = library[id], let state = model.exercises[id], state.lastDay.days(until: today) <= 28 else { return [] }
        if let pain = state.lastDiscomfort, pain.days(until: today) <= 21, let other = gentler(exercise) {
            return [CoachSuggestion(id: "pain.\(id)", title: L("Übung war unangenehm"),
                                    text: String(format: L("Bei %@ hast du Beschwerden notiert. %@ trainiert ähnliche Muskeln und ist oft angenehmer. Halten Schmerzen an, lass sie ärztlich abklären."), exercise.name, other.name),
                                    action: .swapExercise(from: id, to: other.id), weight: 100)]
        }
        if state.hardStreak >= 2 || state.belowStreak >= 3, let other = easier(exercise) {
            return [CoachSuggestion(id: "hard.\(id)", title: L("Etwas zu schwer"),
                                    text: String(format: L("%@ war mehrmals zu schwer. Mit %@ baust du dieselbe Bewegung in Ruhe auf."), exercise.name, other.name),
                                    action: .swapExercise(from: id, to: other.id), weight: 80)]
        }
        if state.topStreak >= 2, !exercise.isLoaded, state.lastTechnique != .unsure, let harder = exercise.harder.flatMap({ library[$0] }), Suitability.isAllowed(harder, for: profile) {
            return [CoachSuggestion(id: "ready.\(id)", title: L("Bereit für die nächste Stufe"),
                                    text: String(format: L("Du schaffst bei %@ sicher das obere Ziel. %@ ist der nächste Schritt."), exercise.name, harder.name),
                                    action: .swapExercise(from: id, to: harder.id), weight: 70)]
        }
        if state.sessions >= 6, let trend = state.weeklyTrend, trend < 0.0005, state.points.count >= 6,
           let other = library.alternatives(for: exercise, profile: profile, limit: 4).first(where: { $0.difficulty <= TrainingRules(profile).maxDifficulty }) {
            return [CoachSuggestion(id: "plateau.\(id)", title: L("Seit Wochen gleich"),
                                    text: String(format: L("%@ entwickelt sich gerade kaum weiter. Das ist normal. Eine Weile %@ setzt einen neuen Reiz, oder du bleibst dran und schläfst und isst ausreichend."), exercise.name, other.name),
                                    action: .swapExercise(from: id, to: other.id), weight: 45)]
        }
        return []
    }

    private func easier(_ exercise: Exercise) -> Exercise? {
        if let easier = exercise.easier.flatMap({ library[$0] }), Suitability.isAllowed(easier, for: profile) { return easier }
        return library.alternatives(for: exercise, profile: profile, limit: 8).first { $0.difficulty < exercise.difficulty }
    }

    private func gentler(_ exercise: Exercise) -> Exercise? {
        func strain(_ e: Exercise) -> Int { e.stress.values.reduce(0, +) }
        let options = library.alternatives(for: exercise, profile: profile, limit: 10).filter { $0.difficulty <= max(exercise.difficulty, TrainingRules(profile).maxDifficulty) }
        return options.min { (strain($0), $0.difficulty.rawValue) < (strain($1), $1.difficulty.rawValue) }.flatMap { strain($0) < max(1, strain(exercise)) ? $0 : options.first }
    }

    // MARK: Plan

    private func planSuggestions(_ plan: TrainingPlan, finished: [WorkoutLog], today: DayKey) -> [CoachSuggestion] {
        var result: [CoachSuggestion] = []
        let recent = finished.filter { $0.planID == plan.id && $0.day.days(until: today) <= 28 }
        // Zu umfangreich: regelmäßig Sätze offen gelassen oder deutlich überzogen.
        let last = recent.suffix(3)
        if last.count == 3 {
            let short = last.filter { log in
                guard let session = plan.sessions.first(where: { $0.id == log.plannedSessionID }) else { return false }
                return Double(log.workSetCount) < Double(session.totalSets) * 0.75
            }.count
            let long = last.filter { Double($0.minutes) > Double(profile.minutesPerSession) * 1.3 && $0.minutes < 240 }.count
            if short >= 2 || long >= 2, let session = plan.nextSession(after: finished) {
                result.append(CoachSuggestion(id: "size.\(plan.id.uuidString)", title: L("Plan passt nicht in deine Zeit"),
                                              text: short >= 2 ? L("Zuletzt blieben öfter Sätze offen. Eine kürzere Einheit, die du ganz schaffst, bringt mehr.") : L("Deine Einheiten dauern deutlich länger als geplant. Mit etwas weniger Sätzen passt es wieder."),
                                              action: .reduceSets(sessionID: session.id), weight: 75))
            }
        }
        // Regelmäßigkeit: geplante Tage deutlich verfehlt.
        let start = max(plan.createdOn, today.adding(days: -28))
        if start.days(until: today) >= 21, plan.weekdays.count >= 3 {
            let weeks = Double(start.days(until: today)) / 7
            let perWeek = Double(finished.filter { $0.day >= start }.count) / weeks
            let fitting = max(2, Int(perWeek.rounded()))
            if perWeek > 0.4, perWeek < Double(plan.weekdays.count) * 0.65, fitting < plan.weekdays.count {
                result.append(CoachSuggestion(id: "days.\(plan.weekdays.count)", title: L("Weniger Tage, bessere Wochen"),
                                              text: String(format: L("Du schaffst zurzeit etwa %@ Einheiten pro Woche. Ein Plan mit %d Tagen verteilt alles passend darauf."), Fmt.number(perWeek), fitting),
                                              action: .fewerDays(fitting), weight: 60))
            }
        }
        // Entlastung nach mehreren harten Wochen.
        let hard = finished.filter { $0.day.days(until: today) <= 42 }
        let efforts = hard.suffix(6).compactMap(\.perceivedEffort)
        if hard.count >= 12, efforts.count >= 4, (efforts.map(Double.init).mean ?? 0) >= 8.2 {
            result.append(CoachSuggestion(id: "deload.\(today.startOfWeek().value)", title: L("Zeit für eine leichte Woche"),
                                          text: L("Deine letzten Einheiten waren durchgehend sehr anstrengend. Eine Woche mit weniger Sätzen hilft beim Erholen, danach geht es meist besser weiter."),
                                          action: .lighterWeek, weight: 65))
        }
        return result
    }

    private func generalSuggestions(_ finished: [WorkoutLog], today: DayKey) -> [CoachSuggestion] {
        var result: [CoachSuggestion] = []
        if let next = TrainingLevel(rawValue: profile.planningLevel.rawValue + 1) {
            let window = finished.filter { $0.day.days(until: today) <= 90 }
            let needed = profile.planningLevel == .beginner ? 24 : 60
            let clean = window.flatMap(\.exercises).filter { $0.technique != nil }
            let share = clean.isEmpty ? 0 : Double(clean.filter { $0.technique == .clean }.count) / Double(clean.count)
            if window.count >= needed, share >= 0.8 {
                result.append(CoachSuggestion(id: "level.\(next.rawValue)", title: L("Du bist weiter als dein Level"),
                                              text: String(format: L("%d Einheiten in drei Monaten und sichere Technik: Das Level „%@“ passt inzwischen besser."), window.count, next.title),
                                              action: .raiseLevel(next), weight: 50))
            }
        }
        // Lange nicht trainierte große Muskeln.
        if finished.count >= 6 {
            let neglected = [Muscle.quads, .hamstrings, .upperBack, .chestMid].filter { muscle in
                guard let last = model.lastTrained[muscle] else { return true }
                return last.days(until: today) >= 14
            }
            if let muscle = neglected.first, finished.last!.day.days(until: today) <= 10 {
                result.append(CoachSuggestion(id: "neglected.\(muscle.rawValue)", title: String(format: L("Zu kurz gekommen: %@"), muscle.title),
                                              text: L("Seit mindestens zwei Wochen hast du diesen Bereich kaum trainiert. Eine kurze Einheit bringt das Training wieder ins Gleichgewicht."),
                                              action: .openMusclePicker(muscle), weight: 40))
            }
        }
        return result
    }

    // MARK: Übernehmen

    /// Wendet einen Vorschlag auf den Plan an.
    public func apply(_ action: CoachAction, to plan: TrainingPlan, generator: PlanGenerator) -> TrainingPlan {
        var plan = plan
        switch action {
        case let .swapExercise(from, to):
            guard let exercise = library[to] else { return plan }
            for s in plan.sessions.indices {
                guard !plan.sessions[s].exercises.contains(where: { $0.exerciseID == to }) else { continue }
                for e in plan.sessions[s].exercises.indices where plan.sessions[s].exercises[e].exerciseID == from {
                    plan.sessions[s].exercises[e] = generator.replace(plan.sessions[s].exercises[e], with: exercise, profile: profile)
                }
            }
        case .reduceSets:
            for s in plan.sessions.indices { Self.shorten(&plan.sessions[s], by: 0.25) }
        case .lighterWeek:
            for s in plan.sessions.indices { Self.shorten(&plan.sessions[s], by: 0.4) }
        case let .fewerDays(days):
            var adjusted = profile
            adjusted.daysPerWeek = days
            adjusted.weekdays = TrainingRules.weekdays(for: days)
            plan = generator.makePlan(PlanRequest(profile: adjusted, split: plan.split == .custom ? .custom : .automatic, muscles: Set(plan.focus), seed: plan.seed ?? 1))
        case .raiseLevel, .openMusclePicker, .logFood, .none: break
        }
        for s in plan.sessions.indices { plan.sessions[s].minutes = generator.minutes(of: plan.sessions[s], profile: profile) }
        return plan
    }

    /// Kürzt eine Einheit: zuerst einzelne Sätze, dann die letzte Übung.
    public static func shorten(_ session: inout PlannedSession, by share: Double) {
        var remove = Int((Double(session.totalSets) * share).rounded())
        while remove > 0, let i = session.exercises.indices.filter({ session.exercises[$0].sets > 2 }).max(by: { (session.exercises[$0].sets, $0) < (session.exercises[$1].sets, $1) }) {
            session.exercises[i].sets -= 1
            remove -= 1
        }
        while remove >= 2, session.exercises.count > 3 {
            remove -= session.exercises.removeLast().sets
        }
    }
}
