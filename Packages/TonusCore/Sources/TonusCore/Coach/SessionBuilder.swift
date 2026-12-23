import Foundation

/// Füllt die Plätze einer Einheit und passt sie an Zeit und Wochenumfang an.
struct SessionBuilder: Sendable {
    let library: ExerciseLibrary
    let settings: AppSettings
    let model: CoachModel?
    let profile: UserProfile
    let rules: TrainingRules
    var focus: Set<Muscle> = []
    var lighter = false
    private var random: SeededRandom
    private var used: [String: Int] = [:]

    init(library: ExerciseLibrary, settings: AppSettings, model: CoachModel?, profile: UserProfile, seed: UInt64) {
        self.library = library; self.settings = settings; self.model = model; self.profile = profile
        rules = TrainingRules(profile)
        random = SeededRandom(seed: seed)
    }

    /// Bewährte Standardübungen, die bei sonst gleicher Eignung Vorrang haben.
    private static let staples: Set<String> = [
        "bench_press_barbell", "bench_press_dumbbell", "incline_press_dumbbell", "incline_press_barbell", "chest_press_machine", "push_up", "push_up_knee",
        "overhead_press_barbell", "overhead_press_dumbbell", "shoulder_press_machine", "lateral_raise_dumbbell", "lateral_raise_cable", "face_pull", "reverse_pec_deck",
        "pull_up", "chin_up", "pull_up_assisted", "lat_pulldown", "lat_pulldown_close", "row_barbell", "row_dumbbell", "row_cable", "row_chest_supported", "row_machine", "row_inverted", "row_band",
        "squat_back_barbell", "squat_goblet", "squat_dumbbell", "squat_bodyweight", "leg_press", "split_squat_bulgarian", "lunge_reverse_dumbbell", "lunge_bodyweight", "step_up",
        "deadlift_barbell", "deadlift_romanian_barbell", "deadlift_romanian_dumbbell", "hip_thrust_barbell", "hip_thrust", "glute_bridge", "leg_curl_seated", "leg_curl_lying", "leg_extension",
        "calf_raise", "calf_raise_machine", "calf_raise_dumbbell", "curl_dumbbell", "curl_ez", "curl_hammer", "curl_cable", "curl_band",
        "triceps_pushdown", "triceps_overhead_cable", "triceps_overhead_dumbbell", "triceps_band", "pec_deck", "cable_fly",
        "plank", "dead_bug", "pallof_press", "plank_side", "cable_crunch", "reverse_crunch", "back_extension", "hip_abduction_machine", "hip_adduction_machine",
    ]
    /// Einstiegsstufen, die nur bei Bedarf (Alter, Einschränkung) vorgeschlagen werden. Eher kommt eine andere Übung zweimal pro Woche.
    private static let gentle: Set<String> = ["push_up_wall", "squat_box", "plank_knee", "plank_side_knee", "hip_hinge_drill", "breathing_90_90"]

    private struct Draft { var slot: Slot; var planned: PlannedExercise; var exercise: Exercise }

    // MARK: Einheit bauen

    /// `filling`: frei gewählte Muskeln, für die weitere Übungen dazukommen, wenn nach den Plätzen noch Zeit bleibt.
    /// `share`: Anteil des Wochenumfangs, der je Muskel in dieser einen Einheit sinnvoll ist.
    mutating func build(name: String, slots: [Slot], focus sessionFocus: [Muscle], minutes: Int, filling: Set<Muscle> = [], share: Double = 0.6) -> PlannedSession {
        var drafts: [Draft] = []
        var spare: [Draft] = []
        let warmupTime = minutes >= 40 ? 6.0 : (minutes >= 25 ? 4.0 : 2.5)
        // „Beweglichkeit“ heißt: Am Ende jeder Einheit bleibt Zeit zum Dehnen.
        let stretchCount = profile.styles.contains(.mobility) && minutes >= 20 && slots.contains { ![.mobility, .cardio].contains($0.patterns[0]) && $0.role != .core } ? (minutes >= 40 ? 3 : 2) : 0
        let budget = Double(max(10, minutes)) - warmupTime - Double(stretchCount) * 1.4
        for slot in slots.sorted(by: { ($0.priority, $0.role.rawValue) < ($1.priority, $1.role.rawValue) }) {
            guard let exercise = pick(slot, taken: drafts.map(\.exercise)) else { continue }
            let draft = Draft(slot: slot, planned: prescribe(exercise, role: slot.role, minutes: minutes), exercise: exercise)
            if slot.priority == 1 || time(drafts + [draft]) <= budget * 1.04 { drafts.append(draft); used[exercise.id, default: 0] += 1 } else { spare.append(draft) }
        }
        if profile.styles.contains(.conditioning), minutes >= 30, let exercise = pick(Slot(patterns: [.conditioning], role: .finisher, priority: 3), taken: drafts.map(\.exercise)) {
            let draft = Draft(slot: Slot(patterns: [.conditioning], role: .finisher, priority: 3), planned: prescribe(exercise, role: .finisher), exercise: exercise)
            if time(drafts + [draft]) <= budget * 1.1 { drafts.append(draft) }
        }
        if !filling.isEmpty { fill(&drafts, for: filling, share: share, budget: budget, minutes: minutes) }
        fit(&drafts, spare: spare, budget: budget, share: filling.isEmpty ? nil : share)
        drafts += stretches(after: drafts, count: stretchCount)
        // Bei freier Auswahl zuerst die gewählten Muskeln, dann der Ausgleich, dann Übungen, bei denen sie nur mithelfen.
        let selected = Set(filling.map(TrainingVolume.merged))
        func place(_ draft: Draft) -> Int { draft.slot.role == .finisher ? 3 : filling.isEmpty || !selected.isDisjoint(with: draft.exercise.primary.map(TrainingVolume.merged)) ? 0 : (draft.slot.isBalance ? 1 : 2) }
        drafts.sort { (place($0), $0.slot.role.rawValue, $0.slot.priority) < (place($1), $1.slot.role.rawValue, $1.slot.priority) }
        var session = PlannedSession(name: name, focus: sessionFocus, warmup: warmup(for: drafts.map(\.exercise), minutes: warmupTime), exercises: drafts.map(\.planned), minutes: 0)
        session.minutes = totalMinutes(session)
        return session
    }

    /// Dehnübungen für die Muskeln, die am meisten gearbeitet haben.
    private mutating func stretches(after drafts: [Draft], count: Int) -> [Draft] {
        var result: [Draft] = []
        for (muscle, _) in volume(drafts).sorted(by: { ($0.value, $1.key.rawValue) > ($1.value, $0.key.rawValue) }) where result.count < count {
            let slot = Slot(patterns: [.mobility], role: .finisher, priority: 3, muscles: [muscle])
            guard let exercise = pick(slot, taken: (drafts + result).map(\.exercise), where: { $0.tracking == .duration }) else { continue }
            result.append(Draft(slot: slot, planned: prescribe(exercise, role: .finisher), exercise: exercise))
        }
        return result
    }

    /// Ergänzt Übungen für die gewählten Muskeln: erst solche, die sie direkt trainieren, dann solche, bei denen sie mithelfen.
    /// Hört auf, sobald die Zeit reicht, der Umfang je Muskel ausgeschöpft ist oder nichts Passendes mehr übrig bleibt.
    private mutating func fill(_ drafts: inout [Draft], for selected: Set<Muscle>, share: Double, budget: Double, minutes: Int) {
        for helping in [false, true] {
            while drafts.count < 8, time(drafts) < budget * (helping ? 0.75 : 0.85), let draft = extra(for: selected, helping: helping, after: drafts, share: share, budget: budget, minutes: minutes) {
                drafts.append(draft)
                used[draft.exercise.id, default: 0] += 1
            }
        }
    }

    private mutating func extra(for selected: Set<Muscle>, helping: Bool, after drafts: [Draft], share: Double, budget: Double, minutes: Int) -> Draft? {
        let volume = volume(drafts), taken = drafts.map(\.exercise)
        // Die Regionen der Brust arbeiten immer zusammen und gelten hier als Helfer füreinander.
        let wanted = helping ? Set(selected.map(TrainingVolume.merged)) : selected
        var best: (Draft, Double)?
        for exercise in library.all where ![.mobility, .cardio, .plyo].contains(exercise.type) {
            let trained = helping ? Set(exercise.allMuscles.map(TrainingVolume.merged)) : Set(exercise.primary)
            guard !wanted.isDisjoint(with: trained) else { continue }
            if helping, taken.contains(where: { $0.pattern == exercise.pattern }) { continue }
            // Leichtere und schwerere Stufen einer gewählten Übung bringen nichts Neues.
            guard Suitability.isAllowed(exercise, for: profile), !taken.contains(where: { $0.id == exercise.id || $0.easier == exercise.id || $0.harder == exercise.id || exercise.easier == $0.id || exercise.harder == $0.id }) else { continue }
            let slot = Slot(patterns: [exercise.pattern], role: exercise.primary.contains { $0.group == .core } ? .core : .accessory, priority: helping ? 5 : 4)
            guard let score = score(exercise, slot: slot, position: 0, taken: taken) else { continue }
            let draft = Draft(slot: slot, planned: prescribe(exercise, role: slot.role, minutes: minutes), exercise: exercise)
            guard hasRoom(for: exercise, sets: draft.planned.sets, after: volume, share: share), time(drafts + [draft]) <= budget * 1.04 else { continue }
            let value = score + random.unit() * 2.4
            if best == nil || value > best!.1 { best = (draft, value) }
        }
        return best?.0
    }

    private func volume(_ drafts: [Draft]) -> [Muscle: Double] { TrainingVolume.sets(drafts.map { ($0.exercise, Double($0.planned.sets)) }) }

    /// Ob die Muskeln an diesem Tag noch weitere Sätze vertragen. Helfer und der Rumpf, der sich schnell erholt, dürfen näher an die Wochengrenze.
    private func hasRoom(for exercise: Exercise, sets: Int, after volume: [Muscle: Double], share: Double) -> Bool {
        let direct = Set(exercise.primary.map(TrainingVolume.merged))
        return TrainingVolume.sets([(exercise, Double(sets))]).allSatisfy { muscle, added in
            let part = direct.contains(muscle) && muscle.group != .core ? share : max(share, min(0.9, share * 1.5))
            return volume[muscle, default: 0] + added <= Double(rules.weeklySets(for: muscle).upperBound) * part + 0.5
        }
    }

    /// Bringt die Einheit in den Zeitrahmen: kürzen, im Wechsel ausführen oder auffüllen.
    private func fit(_ drafts: inout [Draft], spare: [Draft], budget: Double, share: Double?) {
        if time(drafts) > budget * 1.04 { pairAccessories(&drafts) }
        while time(drafts) > budget * 1.04, let i = drafts.indices.filter({ drafts[$0].planned.sets > 2 }).max(by: { (drafts[$0].slot.priority, drafts[$0].planned.sets) < (drafts[$1].slot.priority, drafts[$1].planned.sets) }) {
            drafts[i].planned.sets -= 1
        }
        while time(drafts) > budget * 1.12, drafts.count > 2, let i = drafts.indices.max(by: { (drafts[$0].slot.priority, drafts[$0].slot.role.rawValue, $0) < (drafts[$1].slot.priority, drafts[$1].slot.role.rawValue, $1) }) {
            drafts.remove(at: i)
        }
        while time(drafts) > budget * 1.12, let i = drafts.indices.filter({ drafts[$0].planned.sets > 1 }).max(by: { drafts[$0].planned.sets < drafts[$1].planned.sets }) {
            drafts[i].planned.sets -= 1
        }
        for draft in spare where time(drafts + [draft]) <= budget * 1.04 && !drafts.contains(where: { $0.exercise.id == draft.exercise.id }) { drafts.append(draft) }
        guard !lighter else { return }
        var guardCounter = 0
        while time(drafts) < budget * 0.9, guardCounter < 12 {
            guardCounter += 1
            let volume = volume(drafts)
            let options = drafts.indices.filter { i in
                let draft = drafts[i]
                if let share, !hasRoom(for: draft.exercise, sets: 1, after: volume, share: share) { return false }
                let limit = draft.slot.role == .main || draft.slot.role == .support ? rules.maxSetsPerExercise : min(rules.maxSetsPerExercise, focus.isDisjoint(with: draft.exercise.primary) ? 3 : 4)
                return draft.planned.sets < limit && draft.slot.role != .finisher && !draft.slot.isBalance && ![.mobility, .cardio].contains(draft.exercise.type)
            }
            guard let i = options.min(by: { rank(drafts[$0]) < rank(drafts[$1]) }) else { break }
            drafts[i].planned.sets += 1
            if time(drafts) > budget * 1.04 { drafts[i].planned.sets -= 1; break }
        }
    }

    private func rank(_ draft: Draft) -> Double {
        let focused = focus.isDisjoint(with: draft.exercise.primary) ? 0.0 : -1.5
        return Double(draft.planned.sets) + Double(draft.slot.role.rawValue) * 0.4 + focused
    }

    /// Zwei Ergänzungen im Wechsel sparen Pausenzeit, wenn sie verschiedene Muskeln treffen.
    private func pairAccessories(_ drafts: inout [Draft]) {
        var group = 1
        let candidates = drafts.indices.filter { [.accessory, .core].contains(drafts[$0].slot.role) && drafts[$0].exercise.type != .cardio }
        var open = candidates
        while let first = open.first {
            open.removeFirst()
            guard let partner = open.first(where: { Set(drafts[$0].exercise.allMuscles).isDisjoint(with: drafts[first].exercise.primary) && Set(drafts[first].exercise.allMuscles).isDisjoint(with: drafts[$0].exercise.primary) }) else { continue }
            open.removeAll { $0 == partner }
            drafts[first].planned.superset = group
            drafts[partner].planned.superset = group
            let sets = min(drafts[first].planned.sets, drafts[partner].planned.sets)
            drafts[first].planned.sets = sets
            drafts[partner].planned.sets = sets
            group += 1
        }
    }

    // MARK: Übung wählen

    private mutating func pick(_ slot: Slot, taken: [Exercise], where fits: (Exercise) -> Bool = { _ in true }) -> Exercise? {
        var best: (Exercise, Double)?
        for exercise in library.all where fits(exercise) {
            guard let position = slot.patterns.firstIndex(of: exercise.pattern), !taken.contains(where: { $0.id == exercise.id }) else { continue }
            if !slot.muscles.isEmpty, slot.muscles.isDisjoint(with: exercise.primary) { continue }
            guard Suitability.isAllowed(exercise, for: profile) else { continue }
            guard let score = score(exercise, slot: slot, position: position, taken: taken) else { continue }
            let value = score + random.unit() * 2.4
            if best == nil || value > best!.1 { best = (exercise, value) }
        }
        return best?.0
    }

    private func score(_ exercise: Exercise, slot: Slot, position: Int, taken: [Exercise]) -> Double? {
        let state = model?.exercises[exercise.id]
        let mastered = (state?.sessions ?? 0) >= 3 && state?.lastTechnique == .clean
        if exercise.difficulty > rules.maxDifficulty, !mastered { return nil }
        var score = 10 - Double(position) * 6
        // Aufgabe im Plan
        switch slot.role {
        case .main: score += exercise.type == .compound ? 6 : (exercise.type == .stability || exercise.type == .mobility ? -8 : (exercise.type == .plyo ? -5 : -2))
        case .support: score += exercise.type == .compound ? 3 : 0
        case .accessory: score += exercise.type == .isolation ? 3 : (exercise.type == .plyo ? -4 : 0)
        case .core: score += exercise.type == .mobility ? -6 : 0
        case .finisher: break
        }
        // Können
        score += exercise.difficulty == rules.maxDifficulty ? 2 : (exercise.difficulty.rawValue == rules.maxDifficulty.rawValue - 1 ? 1 : -2)
        // Fortgeschrittene beginnen nicht auf der leichteren Stufe derselben Körpergewichtsübung.
        if rules.level > .beginner, exercise.tracking == .bodyweightReps, let harder = exercise.harder.flatMap({ library[$0] }), harder.difficulty <= rules.maxDifficulty, Suitability.isAllowed(harder, for: profile) { score -= 6 }
        // Ausrüstung und Vorlieben
        let loaded = exercise.tracking == .weightReps
        if profile.styles.contains(.calisthenics) { score += loaded ? -3 : 5 } else if loaded { score += 4 }
        if profile.styles.contains(.strength), slot.role == .main, exercise.allEquipment.contains(.barbell) { score += rules.level == .beginner ? 0 : 3 }
        if rules.level == .beginner, exercise.allEquipment.contains(.barbell) { score -= 2 }
        if profile.ageBand == .senior, exercise.allEquipment.contains(.machine) { score += 2 }
        if exercise.allEquipment.contains(.machine), !profile.fitsMachines { score -= 4 }
        if profile.isMinor, exercise.youth == .technique { score -= rules.level == .beginner ? 5 : 2 }
        if Self.staples.contains(exercise.id) { score += 2.5 }
        if Self.gentle.contains(exercise.id), profile.ageBand != .senior, profile.ageBand != .child { score -= 9 }
        // Gelenke
        let strain = exercise.stress.values.reduce(0, +)
        score -= Double(strain) * (rules.level == .beginner || profile.isMinor ? 0.7 : 0.3)
        for joint in profile.limitations { score -= Double(exercise.stressLevel(joint)) * 5 }
        // Schwerpunkt
        if !focus.isDisjoint(with: exercise.primary) { score += 5 } else if !focus.isDisjoint(with: exercise.secondary) { score += 1.5 }
        // Erfahrung aus dem Protokoll
        if let state {
            score += (state.preference - 0.5) * 8
            if state.sessions > 0 { score += 2.5 }
            if let pain = state.lastDiscomfort, pain.days(until: .today()) < 45 { score -= 14 }
            if state.hardStreak >= 2 { score -= 5 }
            if let harder = exercise.harder, state.topStreak >= 2, exercise.tracking == .bodyweightReps, library[harder] != nil { score -= 4 }
        }
        if let easier = exercise.easier, let state = model?.exercises[easier], state.topStreak >= 2 { score += 5 }
        if settings.favoriteExercises.contains(exercise.id) { score += 5 }
        // Abwechslung innerhalb von Einheit und Woche
        score -= Double(used[exercise.id] ?? 0) * 6
        if taken.contains(where: { $0.pattern == exercise.pattern && $0.primary == exercise.primary }) { score -= 5 }
        if slot.patterns.count > 1, taken.contains(where: { $0.pattern == exercise.pattern }) { score -= 5 }
        // Höchstens eine Übung pro Einheit, die den unteren Rücken stark fordert.
        if exercise.stressLevel(.lowerBack) >= 2, taken.contains(where: { $0.stressLevel(.lowerBack) >= 2 }) { score -= 8 }
        return score
    }

    // MARK: Sätze, Wiederholungen, Pausen

    func prescribe(_ exercise: Exercise, role: SlotRole, minutes: Int = 45) -> PlannedExercise {
        var sets: Int
        var low = exercise.rangeLow
        var high = exercise.rangeHigh
        var rest = exercise.rest
        var reserve = rules.reserve
        switch role {
        case .main: sets = rules.mainSets
        case .support: sets = max(2, rules.mainSets - (rules.mainSets > 3 ? 1 : 0))
        case .accessory, .core: sets = rules.accessorySets
        case .finisher: sets = 3
        }
        switch exercise.tracking {
        case .weightReps:
            if profile.styles.contains(.strength), role == .main || role == .support, exercise.type == .compound {
                low = max(low - 1, 4); high = max(low + 2, high - 2); rest = Int(Double(rest) * 1.15)
            } else if profile.styles.contains(.endurance), !profile.styles.contains(.strength), !profile.styles.contains(.muscle) {
                low = max(12, low); high = max(18, high); rest = max(40, rest * 6 / 10)
            }
            if low < rules.minReps { high = max(high, rules.minReps + 4); low = rules.minReps }
        case .bodyweightReps, .assistedReps:
            if profile.styles.contains(.endurance), !profile.styles.contains(.strength) { high += 5; rest = max(30, rest * 7 / 10) }
        case .duration, .weightDuration:
            if rules.level == .beginner { high = max(low, (low + high) / 2) }
        case .minutes:
            sets = 1; reserve = 4
            let goal = (role == .finisher || role == .main ? min(minutes / 2, 20) : 10).clamped(to: exercise.rangeLow ... exercise.rangeHigh)
            low = goal; high = goal; rest = 0
        }
        if exercise.type == .mobility { sets = 1; reserve = 4 }
        if exercise.type == .plyo { reserve = 4 }
        if lighter { sets = max(1, sets - 1); reserve += 1 }
        if profile.ageBand == .senior { rest = Int(Double(rest) * 1.15) }
        rest = rest == 0 ? 0 : max(10, Int((Double(rest) / 15).rounded()) * 15)
        return PlannedExercise(exerciseID: exercise.id, sets: sets, low: low, high: high, rest: rest, reserve: reserve)
    }

    // MARK: Zeit

    /// Dauer eines Satzes in Sekunden, bei einseitigen Übungen für beide Seiten.
    private func work(_ planned: PlannedExercise, _ exercise: Exercise) -> Double {
        let average = Double(planned.low + planned.high) / 2
        let seconds: Double = switch exercise.tracking {
        case .minutes: average * 60
        case .duration, .weightDuration: average + 5
        case .weightReps, .bodyweightReps, .assistedReps: average * 3.3 + 6
        }
        return exercise.unilateral ? seconds * 1.8 : seconds
    }

    private func time(_ drafts: [Draft]) -> Double { minutes(drafts.map { ($0.planned, $0.exercise) }) }

    private func minutes(_ list: [(PlannedExercise, Exercise)]) -> Double {
        var seconds = 0.0
        var groups: [Int: [(PlannedExercise, Exercise)]] = [:]
        for (planned, exercise) in list {
            if let group = planned.superset { groups[group, default: []].append((planned, exercise)); continue }
            let sets = Double(planned.sets)
            seconds += sets * work(planned, exercise) + max(0, sets - 1) * Double(planned.rest)
            // Auf- und Umbau samt Aufwärmsätzen
            seconds += exercise.type == .mobility ? 10 : (exercise.tracking == .weightReps && exercise.type == .compound ? 120 : 45)
        }
        for group in groups.values {
            let sets = Double(group.map(\.0.sets).max() ?? 0)
            let rest = Double(group.map(\.0.rest).max() ?? 0)
            seconds += sets * group.reduce(0) { $0 + work($1.0, $1.1) } + max(0, sets - 1) * rest + 60
        }
        return seconds / 60
    }

    func totalMinutes(_ session: PlannedSession) -> Int {
        let main = session.exercises.compactMap { planned in library[planned.exerciseID].map { (planned, $0) } }
        let warm = session.warmup.compactMap { planned in library[planned.exerciseID].map { (planned, $0) } }
        return max(5, Int((minutes(main) + minutes(warm)).rounded()))
    }

    // MARK: Aufwärmen

    private func warmup(for exercises: [Exercise], minutes: Double) -> [PlannedExercise] {
        let patterns = Set(exercises.map(\.pattern))
        guard !patterns.isEmpty, !patterns.isSubset(of: [.mobility, .cardio, .antiext]) else { return [] }
        var ids: [String] = []
        if profile.equipment.contains(.machine), minutes >= 6 { ids.append("cross_trainer") } else if !profile.limitations.contains(.ankle), !profile.limitations.contains(.knee), profile.ageBand != .senior { ids.append("jumping_jack") }
        if !patterns.isDisjoint(with: [.squat, .lunge, .kneeext]) { ids += ["leg_swings", "ankle_mobility"] }
        if !patterns.isDisjoint(with: [.hinge, .hipext, .kneeflex]) { ids.append("hip_hinge_drill") }
        if !patterns.isDisjoint(with: [.hpush, .vpush, .fly, .latraise]) { ids += profile.equipment.contains(.band) ? ["shoulder_pass_through"] : ["arm_circles"] }
        if !patterns.isDisjoint(with: [.hpull, .vpull, .reardelt]) { ids.append("thoracic_rotation") }
        ids.append("cat_cow")
        var result: [PlannedExercise] = []
        for id in ids {
            guard let exercise = library[id], Suitability.isAllowed(exercise, for: profile), !exercises.contains(where: { $0.id == id }) else { continue }
            var planned = prescribe(exercise, role: .accessory)
            planned.sets = 1
            planned.rest = 0
            if exercise.tracking == .minutes { planned.low = 3; planned.high = 3 }
            if exercise.tracking == .duration { planned.high = planned.low }
            if self.minutes((result + [planned]).compactMap { p in library[p.exerciseID].map { (p, $0) } }) > minutes { continue }
            result.append(planned)
        }
        return result
    }

    // MARK: Wochenumfang

    static func weeklySets(_ sessions: [PlannedSession], library: ExerciseLibrary, perWeek: Double) -> [Muscle: Double] {
        var result: [Muscle: Double] = [:]
        for session in sessions {
            for planned in session.exercises {
                guard let exercise = library[planned.exerciseID], ![.mobility, .cardio].contains(exercise.type) else { continue }
                for muscle in exercise.primary { result[muscle, default: 0] += Double(planned.sets) * perWeek }
                for muscle in exercise.secondary { result[muscle, default: 0] += Double(planned.sets) * 0.5 * perWeek }
            }
        }
        return result
    }

    /// Direkte Sätze für die ganze Brust, denn ihre Regionen arbeiten immer zusammen.
    private func chestSets(_ sessions: [PlannedSession], perWeek: Double) -> Double {
        sessions.flatMap(\.exercises).reduce(0) { sum, planned in
            library[planned.exerciseID]?.primary.contains { $0.group == .chest } == true ? sum + Double(planned.sets) * perWeek : sum
        }
    }

    /// Kürzt überlastete Muskeln und gibt Schwerpunkten mehr Sätze, solange Zeit bleibt.
    func balanceWeek(_ sessions: inout [PlannedSession], perWeek: Double, minutes: Int) {
        let chestLimit = Double(rules.weeklySets(for: .chestMid).upperBound) * (focus.contains { $0.group == .chest } ? 1.25 : 1)
        while chestSets(sessions, perWeek: perWeek) > chestLimit {
            var target: (Int, Int)?
            for s in sessions.indices {
                for e in sessions[s].exercises.indices where library[sessions[s].exercises[e].exerciseID]?.primary.contains(where: { $0.group == .chest }) == true {
                    if target == nil || sessions[s].exercises[e].sets >= sessions[target!.0].exercises[target!.1].sets { target = (s, e) }
                }
            }
            guard let (s, e) = target else { break }
            if sessions[s].exercises[e].sets > 2 { sessions[s].exercises[e].sets -= 1 } else if sessions[s].exercises.count > 3 { sessions[s].exercises.remove(at: e) } else { break }
        }
        for muscle in Muscle.allCases {
            let limit = Double(rules.weeklySets(for: muscle).upperBound) * (focus.contains(muscle) ? 1.15 : 1)
            while Self.weeklySets(sessions, library: library, perWeek: perWeek)[muscle, default: 0] > limit {
                var target: (Int, Int)?
                for s in sessions.indices {
                    for e in sessions[s].exercises.indices where sessions[s].exercises[e].sets > 2 && library[sessions[s].exercises[e].exerciseID]?.primary.contains(muscle) == true {
                        if target == nil || sessions[s].exercises[e].sets > sessions[target!.0].exercises[target!.1].sets { target = (s, e) }
                    }
                }
                guard let (s, e) = target else { break }
                sessions[s].exercises[e].sets -= 1
            }
        }
        for muscle in Muscle.allCases where focus.contains(muscle) {
            let goal = Double(rules.weeklySets(for: muscle).upperBound) * 0.85
            var tries = 0
            while Self.weeklySets(sessions, library: library, perWeek: perWeek)[muscle, default: 0] < goal, tries < 8, muscle.group != .chest || chestSets(sessions, perWeek: perWeek) < chestLimit - 1 {
                tries += 1
                var target: (Int, Int)?
                for s in sessions.indices where totalMinutes(sessions[s]) < minutes {
                    for e in sessions[s].exercises.indices where sessions[s].exercises[e].sets < rules.maxSetsPerExercise {
                        // Dehnen und Technikübungen bleiben bei einem Satz.
                        guard let exercise = library[sessions[s].exercises[e].exerciseID], exercise.primary.contains(muscle), ![.mobility, .cardio].contains(exercise.type) else { continue }
                        if target == nil || sessions[s].exercises[e].sets < sessions[target!.0].exercises[target!.1].sets { target = (s, e) }
                    }
                }
                guard let (s, e) = target else { break }
                sessions[s].exercises[e].sets += 1
            }
        }
        for s in sessions.indices { sessions[s].minutes = totalMinutes(sessions[s]) }
    }
}
