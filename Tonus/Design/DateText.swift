import Foundation
import TonusCore

/// Einheitliche deutsche Datumsangaben.
enum DateText {
    private static func formatter(_ template: String) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.calendar = .tonus
        formatter.dateFormat = template
        return formatter
    }

    private static let longFormat = formatter("EEEE, d. MMMM")
    private static let shortFormat = formatter("d. MMM")
    private static let yearFormat = formatter("d. MMMM yyyy")
    private static let weekdayFormat = formatter("EEEE")
    private static let shortWeekdayFormat = formatter("EEEEEE")
    private static let timeFormat = formatter("HH:mm")

    /// „Mittwoch, 23. Dezember“
    static func long(_ day: DayKey) -> String { longFormat.string(from: day.date()) }
    /// „23. Dez.“
    static func short(_ day: DayKey) -> String { shortFormat.string(from: day.date()) }
    /// „23. Dezember 2026“
    static func year(_ day: DayKey) -> String { yearFormat.string(from: day.date()) }
    static func time(_ date: Date) -> String { timeFormat.string(from: date) }
    static func dateTime(_ date: Date) -> String { short(DayKey(date)) + ", " + time(date) + " " + String(localized: "Uhr") }

    /// „Heute“, „Morgen“, „Freitag“ oder „23. Dez.“
    static func relative(_ day: DayKey, today: DayKey = .today()) -> String {
        switch today.days(until: day) {
        case 0: String(localized: "Heute")
        case 1: String(localized: "Morgen")
        case -1: String(localized: "Gestern")
        case 2 ... 6: weekdayFormat.string(from: day.date())
        default: short(day)
        }
    }

    /// Kürzel eines Wochentags, Montag = 1: „Mo“
    static func weekday(_ number: Int) -> String { ["Mo", "Di", "Mi", "Do", "Fr", "Sa", "So"][(number - 1).clamped(to: 0 ... 6)] }
    static func weekdayName(_ number: Int) -> String { ["Montag", "Dienstag", "Mittwoch", "Donnerstag", "Freitag", "Samstag", "Sonntag"][(number - 1).clamped(to: 0 ... 6)] }
    static func shortWeekday(_ day: DayKey) -> String { shortWeekdayFormat.string(from: day.date()) }

    static func minuteOfDay(_ minute: Int) -> String { String(format: "%02d:%02d", minute / 60, minute % 60) }
}
