import Foundation

/// Grobe Einordnung der Bewegung im Alltag, keine Messung und keine Bewertung.
/// Schritte nach Tudor-Locke und andere (2008, gilt für Erwachsene), Minuten nach den Leitlinien der WHO (2020).
public enum ActivityLevel: Int, CaseIterable, Comparable, Sendable {
    case low, some, active, high

    public static func < (a: ActivityLevel, b: ActivityLevel) -> Bool { a.rawValue < b.rawValue }

    public var title: String {
        switch self {
        case .low: L("eher ruhige Tage")
        case .some: L("etwas Bewegung")
        case .active: L("aktive Tage")
        case .high: L("sehr aktive Tage")
        }
    }

    /// Der höhere Wert zählt: Wer wenig geht, aber viel Rad fährt, ist trotzdem aktiv.
    public static func classify(dailySteps: Double?, weeklyMinutes: Double?) -> ActivityLevel? {
        let bySteps = dailySteps.map { steps -> ActivityLevel in steps < 5000 ? .low : steps < 7500 ? .some : steps < 12_500 ? .active : .high }
        let byMinutes = weeklyMinutes.map { minutes -> ActivityLevel in minutes < 60 ? .low : minutes < 150 ? .some : minutes < 300 ? .active : .high }
        return [bySteps, byMinutes].compactMap { $0 }.max()
    }

    /// Empfehlung der WHO passend zum Alter.
    public static func recommendation(age: Int?) -> String {
        guard let age, age < 18 || age >= 65 else {
            return L("Für Erwachsene empfiehlt die WHO 150 bis 300 Minuten Ausdauer pro Woche, bei hoher Anstrengung die Hälfte, und an zwei Tagen Krafttraining.")
        }
        return age < 18 ? L("Für Kinder und Jugendliche empfiehlt die WHO im Schnitt 60 Minuten Bewegung am Tag, an drei Tagen davon auch kräftigend.")
            : L("Ab 65 empfiehlt die WHO 150 bis 300 Minuten Ausdauer pro Woche, an zwei Tagen Krafttraining und an drei Tagen Übungen für Gleichgewicht und Kraft.")
    }
}
