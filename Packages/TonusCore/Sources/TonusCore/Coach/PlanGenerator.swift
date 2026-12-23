import Foundation

public struct PlanRequest: Sendable {
    public var profile: UserProfile
    public var split: SplitKind
    /// Bei „Individuell“ die gewählten Muskeln, sonst Schwerpunkte.
    public var muscles: Set<Muscle>
    /// Andere Zahl, andere Übungsauswahl.
    public var seed: UInt64

    public init(profile: UserProfile, split: SplitKind = .automatic, muscles: Set<Muscle> = [], seed: UInt64 = 1) {
        self.profile = profile; self.split = split; self.muscles = muscles; self.seed = seed
    }
}

/// Stellt Trainingspläne zusammen: Aufteilung wählen, Plätze mit den am besten passenden Übungen
/// füllen, auf die Zeit zuschneiden und den Wochenumfang je Muskel in den sinnvollen Bereich bringen.
public struct PlanGenerator: Sendable {
    let library: ExerciseLibrary
    let settings: AppSettings
    let model: CoachModel?

    public init(library: ExerciseLibrary, settings: AppSettings, model: CoachModel? = nil) {
        self.library = library; self.settings = settings; self.model = model
    }

    // MARK: Wochenplan

    public func makePlan(_ request: PlanRequest) -> TrainingPlan {
        let profile = request.profile
        let rules = TrainingRules(profile)
        var reasons: [String] = []
        let days = profile.daysPerWeek.clamped(to: 1 ... 6)
        var strengthDays = min(days, rules.maxStrengthDays)
        let onlyMobility = request.split == .automatic && days > 1 && profile.styles.contains(.mobility) && profile.styles.isDisjoint(with: [.strength, .muscle, .endurance, .calisthenics])
        if onlyMobility { strengthDays = min(strengthDays, max(1, days / 2)) }
        let split = resolve(request.split, days: strengthDays, profile: profile)

        if onlyMobility {
            reasons.append(String(format: L("Dir ist Beweglichkeit wichtig: %d von %d Einheiten sind dafür da. Etwas Krafttraining pro Woche bleibt sinnvoll."), days - strengthDays, days))
        } else if split == .custom, days > 3, request.muscles.count < 8 {
            strengthDays = min(strengthDays, 3)
            reasons.append(L("Dieselben Muskeln brauchen Pausentage. Darum trainierst du sie höchstens dreimal pro Woche."))
        } else if strengthDays < days {
            reasons.append(profile.isMinor
                ? String(format: L("Im Wachstum reichen %d Krafteinheiten pro Woche. Die übrigen Tage sind für Ausdauer und Beweglichkeit."), strengthDays)
                : String(format: L("%d Krafteinheiten pro Woche passen zu deinem Level. Die übrigen Tage sind für Ausdauer und Beweglichkeit."), strengthDays))
        }

        let kinds = sessionKinds(split, days: strengthDays, profile: profile)
        var builder = SessionBuilder(library: library, settings: settings, model: model, profile: profile, seed: request.seed)
        builder.focus = request.muscles
        var added: [Muscle] = []
        var sessions: [PlannedSession] = kinds.map { kind in
            var slots = kind.slots
            if case let .custom(i) = kind {
                slots = SessionKind.customSlots(for: request.muscles, variant: i)
                if settings.balancesPlan {
                    added = SessionKind.counterparts(for: request.muscles)
                    slots += added.map { muscle in
                        var slot = SessionKind.customSlots(for: [muscle], variant: 0)[0]
                        slot.priority = 2; slot.role = .accessory; slot.isBalance = true
                        return slot
                    }
                }
            }
            return builder.build(name: kind.name, slots: slots, focus: kind.focus.isEmpty ? Muscle.allCases.filter(request.muscles.contains) : kind.focus, minutes: min(profile.minutesPerSession, rules.maxMinutes),
                                 filling: split == .custom ? request.muscles : [], share: 1 / Double(max(2, kinds.count)))
        }
        let perWeek = kinds.isEmpty ? 1 : Double(min(strengthDays, kinds.count)) / Double(kinds.count)
        builder.balanceWeek(&sessions, perWeek: perWeek, minutes: min(profile.minutesPerSession, rules.maxMinutes))
        let extra = days - strengthDays
        if extra > 0 { sessions = Self.interleave(sessions, with: (0 ..< extra).map { _ in builder.build(name: SessionKind.recovery.name, slots: SessionKind.recovery.slots, focus: [], minutes: min(profile.minutesPerSession, 40)) }) }

        reasons.insert(splitReason(split, days: strengthDays, profile: profile), at: 0)
        reasons += explain(sessions, request: request, rules: rules, added: added)
        return TrainingPlan(name: planName(split, request: request), split: split, focus: Muscle.allCases.filter(request.muscles.contains), sessions: sessions,
                            weekdays: rules.defaultWeekdays, reasons: reasons, seed: request.seed)
    }

    /// Einzelne Einheit für heute, z. B. aus der Körperkarte oder einem Wunsch an den Coach.
    public func makeSession(muscles: Set<Muscle>, profile: UserProfile, minutes: Int, lighter: Bool = false, seed: UInt64 = 1) -> (session: PlannedSession, reasons: [String]) {
        var builder = SessionBuilder(library: library, settings: settings, model: model, profile: profile, seed: seed)
        builder.focus = muscles
        builder.lighter = lighter
        let selected = muscles.isEmpty ? Set(SessionKind.fullBody(0).focus) : muscles
        var slots = muscles.isEmpty ? SessionKind.fullBody(Int(seed % 3)).slots : SessionKind.customSlots(for: selected, variant: Int(seed % 4))
        var reasons: [String] = []
        if settings.balancesPlan, !muscles.isEmpty {
            let added = SessionKind.counterparts(for: selected)
            slots += added.map { muscle in
                var slot = SessionKind.customSlots(for: [muscle], variant: 0)[0]
                slot.priority = 2; slot.role = .accessory; slot.isBalance = true
                return slot
            }
            if !added.isEmpty { reasons.append(String(format: L("Als Ausgleich dabei: %@."), Fmt.list(added.map(\.title)))) }
        }
        let limit = min(minutes, TrainingRules(profile).maxMinutes)
        let name = muscles.isEmpty ? L("Ganzkörper") : [Muscle](selected).summary
        var session = builder.build(name: name.count > 40 ? L("Eigene Auswahl") : name, slots: slots, focus: Muscle.allCases.filter(selected.contains), minutes: limit, filling: muscles)
        if lighter { reasons.append(L("Leichtere Einheit: weniger Sätze und mehr Reserve.")) }
        let trained = Set(session.exercises.compactMap { library[$0.exerciseID] }.flatMap(\.allMuscles).map(TrainingVolume.merged))
        // Ohne eine Übung für die Auswahl wäre der Ausgleich allein irreführend.
        if !muscles.isEmpty, trained.isDisjoint(with: muscles.map(TrainingVolume.merged)) { session.exercises = []; session.warmup = []; session.minutes = 0; return (session, []) }
        let missed = Muscle.allCases.filter { muscles.contains($0) && !trained.contains(TrainingVolume.merged($0)) }
        if !missed.isEmpty { reasons.append(String(format: L("Mit dieser Ausrüstung gibt es keine passende Übung für: %@."), Fmt.list(missed.map(\.title)))) }
        if !muscles.isEmpty, Double(session.minutes) < Double(limit) * 0.75 {
            reasons.append(profile.equipment.isEmpty
                ? L("Ohne Geräte gibt es für diese Auswahl nur wenige Übungen. Mit weiteren Muskeln wird die Einheit länger.")
                : String(format: L("Für diese Auswahl sind weniger als %d Minuten sinnvoll. Mit weiteren Muskeln wird die Einheit länger."), limit))
        }
        if let model {
            let loaded = session.focus.filter { model.recovery(of: $0) == .loaded }
            if !loaded.isEmpty { reasons.append(String(format: L("Kürzlich stark belastet: %@. Halte dich dort zurück."), Fmt.list(loaded.prefix(3).map(\.title)))) }
        }
        return (session, reasons)
    }

    /// Ersatz für eine geplante Übung mit gleichem Umfang.
    public func replace(_ planned: PlannedExercise, with exercise: Exercise, profile: UserProfile) -> PlannedExercise {
        var builder = SessionBuilder(library: library, settings: settings, model: model, profile: profile, seed: 1)
        builder.focus = []
        var result = builder.prescribe(exercise, role: exercise.type == .compound ? .support : .accessory)
        result.id = planned.id
        result.sets = planned.sets
        result.superset = planned.superset
        return result
    }

    public func plannedExercise(_ exercise: Exercise, profile: UserProfile) -> PlannedExercise {
        SessionBuilder(library: library, settings: settings, model: model, profile: profile, seed: 1).prescribe(exercise, role: exercise.type == .compound ? .support : .accessory)
    }

    /// Geschätzte Dauer in Minuten nach manueller Änderung.
    public func minutes(of session: PlannedSession, profile: UserProfile) -> Int {
        SessionBuilder(library: library, settings: settings, model: model, profile: profile, seed: 1).totalMinutes(session)
    }

    // MARK: Aufteilung

    private func resolve(_ split: SplitKind, days: Int, profile: UserProfile) -> SplitKind {
        guard split == .automatic else { return split }
        switch days {
        case ...3: return .fullBody
        case 4: return .upperLower
        case 5: return .upperLower
        default: return .pushPullLegs
        }
    }

    private func sessionKinds(_ split: SplitKind, days: Int, profile: UserProfile) -> [SessionKind] {
        switch split {
        case .fullBody, .automatic: return (0 ..< min(max(days, 1), 3)).map { .fullBody($0) } + (days > 3 ? (3 ..< days).map { .fullBody($0) } : [])
        case .upperLower:
            if days == 5 { return [.upper(0), .lower(0), .push(-1), .pull(-1), .legs(1)] }
            return [.upper(0), .lower(0), .upper(1), .lower(1)] + (days > 5 ? [.upper(0), .lower(0)] : [])
        case .pushPullLegs:
            return days >= 6 ? [.push(0), .pull(0), .legs(0), .push(1), .pull(1), .legs(1)] : [.push(-1), .pull(-1), .legs(-1)]
        case .custom: return (0 ..< max(1, days)).map { .custom($0) }
        }
    }

    private func planName(_ split: SplitKind, request: PlanRequest) -> String {
        guard split == .custom else { return split.title }
        let summary = [Muscle](request.muscles).summary
        return summary.isEmpty || summary.count > 34 ? L("Mein Plan") : summary
    }

    private static func interleave(_ main: [PlannedSession], with extra: [PlannedSession]) -> [PlannedSession] {
        guard !main.isEmpty else { return extra }
        var result = main
        for (i, session) in extra.enumerated() { result.insert(session, at: min(result.count, (i + 1) * (main.count + extra.count) / (extra.count + 1))) }
        return result
    }

    // MARK: Begründung

    private func splitReason(_ split: SplitKind, days: Int, profile: UserProfile) -> String {
        switch split {
        case .fullBody, .automatic: return days == 1
            ? L("Mit einer Einheit pro Woche trainiert Ganzkörper alles einmal.")
            : String(format: L("%d-mal Ganzkörper: Jeder Muskel ist mehrmals pro Woche dran und hat dazwischen Pause."), days)
        case .upperLower: return days == 5
            ? L("Oberkörper und Unterkörper, danach Push, Pull und Beine: So verteilt sich der Umfang auf 5 Tage.")
            : L("Oberkörper und Unterkörper im Wechsel: genug Umfang und mindestens zwei Tage Pause je Muskel.")
        case .pushPullLegs: return L("Drücken, Ziehen und Beine an eigenen Tagen: Zusammenarbeitende Muskeln trainieren gemeinsam und erholen sich gemeinsam.")
        case .custom: return L("Aufgebaut aus den Muskeln, die du ausgewählt hast.")
        }
    }

    private func explain(_ sessions: [PlannedSession], request: PlanRequest, rules: TrainingRules, added: [Muscle]) -> [String] {
        let profile = request.profile
        var reasons: [String] = []
        if let first = sessions.first {
            reasons.append(String(format: L("Eine Einheit dauert etwa %d Minuten: %d Übungen mit %d Arbeitssätzen plus Aufwärmen."), first.minutes, first.exercises.count, first.totalSets))
        }
        reasons.append(String(format: L("Beende jeden Satz, wenn noch etwa %d saubere Wiederholungen möglich wären."), rules.reserve))
        switch profile.ageBand {
        case .child, .youth: reasons.append(L("Unter 18 gilt: Technik zuerst, moderate Gewichte und keine Maximalversuche. Ausreichend essen und schlafen gehört dazu."))
        case .senior: reasons.append(L("Etwas mehr Pause und keine Sprünge, dafür gleichmäßige Kraftarbeit."))
        case .adult, .unknown: break
        }
        if profile.planningLevel < profile.level { reasons.append(String(format: L("Du trainierst noch nicht lange. Umfang und Übungen richten sich darum zunächst nach dem Level „%@“."), profile.planningLevel.title)) }
        if !profile.fitsMachines, profile.equipment.contains(.machine) { reasons.append(L("Viele Maschinen lassen sich für deine Größe schlecht einstellen. Der Plan bevorzugt darum Kabel, Hanteln und Körpergewicht.")) }
        if request.split != .custom, !request.muscles.isEmpty { reasons.append(String(format: L("Schwerpunkt: mehr Sätze für %@."), [Muscle](request.muscles).summary)) }
        if profile.styles.contains(.mobility), profile.minutesPerSession >= 20 { reasons.append(L("Zum Schluss dehnst du die Muskeln, die am meisten gearbeitet haben.")) }
        if !added.isEmpty { reasons.append(String(format: L("Als Ausgleich ergänzt: %@."), Fmt.list(added.map(\.title)))) }
        if !profile.limitations.isEmpty { reasons.append(String(format: L("Schonend für %@: stark belastende Übungen sind ausgeschlossen."), Fmt.list(Joint.allCases.filter(profile.limitations.contains).map(\.title)))) }
        let canPull = library.all.contains { [.vpull, .hpull].contains($0.pattern) && $0.type == .compound && Suitability.isAllowed($0, for: profile) }
        if !canPull, request.split != .custom { reasons.append(L("Ohne Gerät sind Zugübungen kaum möglich. Ein Widerstandsband oder eine Klimmzugstange würde den Plan deutlich verbessern.")) }
        return reasons
    }
}
