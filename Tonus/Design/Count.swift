import Foundation
import TonusCore

/// Anzahl mit richtiger Ein- oder Mehrzahl. Jede Form ist ein eigener Text, damit Übersetzungen beide bekommen.
enum Count {
    static func sets(_ n: Int) -> String { n == 1 ? String(localized: "1 Satz") : String(localized: "\(Fmt.number(Double(n), digits: 0)) Sätze") }
    static func setsDone(_ done: Int, of total: Int) -> String { total == 1 ? String(localized: "\(done) von 1 Satz") : String(localized: "\(done) von \(total) Sätzen") }
    static func exercises(_ n: Int) -> String { n == 1 ? String(localized: "1 Übung") : String(localized: "\(n) Übungen") }
    static func sessions(_ n: Int) -> String { n == 1 ? String(localized: "1 Einheit") : String(localized: "\(Fmt.number(Double(n), digits: 0)) Einheiten") }
    static func portions(_ n: Double) -> String { n == 1 ? String(localized: "1 Portion") : String(localized: "\(Fmt.number(n)) Portionen") }
    static func ingredients(_ n: Int) -> String { n == 1 ? String(localized: "1 Zutat") : String(localized: "\(n) Zutaten") }
    static func daysPerWeek(_ n: Int) -> String { n == 1 ? String(localized: "1 Tag pro Woche") : String(localized: "\(n) Tage pro Woche") }
}
