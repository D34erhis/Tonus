import Foundation

/// Sätze je Muskel für Vergleiche mit dem üblichen Wochenumfang. Hilfsmuskeln zählen halb.
/// Die drei Brustregionen arbeiten fast immer zusammen und gelten hier als ein Muskel (`chestMid`).
public enum TrainingVolume {
    public static func sets(_ items: [(exercise: Exercise, sets: Double)]) -> [Muscle: Double] {
        var result: [Muscle: Double] = [:]
        for (exercise, count) in items where ![.mobility, .cardio].contains(exercise.type) {
            let primary = Set(exercise.primary.map(merged)), secondary = Set(exercise.secondary.map(merged)).subtracting(primary)
            for muscle in primary { result[muscle, default: 0] += count }
            for muscle in secondary { result[muscle, default: 0] += count * 0.5 }
        }
        return result
    }

    /// Umfang eines Plans pro Woche. Einheiten laufen reihum, darum zählt bei wenigen Tagen nur ein Teil.
    public static func weeklySets(of plan: TrainingPlan, library: ExerciseLibrary) -> [Muscle: Double] {
        let all = sets(plan.sessions.flatMap(\.exercises).compactMap { planned in library[planned.exerciseID].map { ($0, Double(planned.sets)) } })
        let count = Double(max(1, plan.sessions.count))
        return all.mapValues { $0 * min(Double(plan.weekdays.count), count) / count }
    }

    public static func title(_ muscle: Muscle) -> String { muscle == .chestMid ? MuscleGroup.chest.title : muscle.title }

    /// Alle Muskeln, die als eigene Zeile erscheinen.
    public static let muscles: [Muscle] = Muscle.allCases.filter { merged($0) == $0 }

    private static func merged(_ muscle: Muscle) -> Muscle { muscle.group == .chest ? .chestMid : muscle }
}
