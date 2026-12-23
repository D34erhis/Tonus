import Foundation

/// Was die Körpergröße für das Training bedeutet. Körpermaße sind Mittelwerte, darum nur gerundete Orientierung.
public enum BodySizeAdvice {
    /// Niedriger ist leichter: Aufstiege und Ausfallschritte mit erhöhtem Fuß.
    private static let steps: Set<String> = ["step_up", "step_up_dumbbell", "split_squat_bulgarian"]
    /// Höher ist leichter: Kniebeugen bis zur Sitzfläche.
    private static let seats: Set<String> = ["squat_box", "squat_single_leg"]

    /// Passende Höhe von Bank oder Kiste. Das Knie liegt im Mittel bei 28,5 % der Körpergröße (Drillis und Contini 1966).
    public static func setup(for exercise: Exercise, profile: UserProfile) -> String? {
        guard let height = profile.heightMeters else { return nil }
        let knee = Int((height * 28.5 / 5).rounded()) * 5
        if steps.contains(exercise.id) { return String(format: L("Bank oder Kiste höchstens kniehoch, bei deiner Größe etwa %d cm. Niedriger ist leichter."), knee) }
        if seats.contains(exercise.id) { return String(format: L("Kniehöhe sind bei deiner Größe etwa %d cm. Eine höhere Sitzfläche macht die Übung leichter."), knee) }
        return nil
    }
}

extension UserProfile {
    /// Kraftmaschinen sind für übliche Erwachsenengrößen gebaut. Die Grenzen sind eine Annahme dieser App.
    var fitsMachines: Bool { heightMeters.map { (1.55 ... 1.95).contains($0) } ?? true }
}
