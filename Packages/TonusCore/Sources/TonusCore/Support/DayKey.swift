import Foundation

/// Kalendertag ohne Uhrzeit, unabhängig von der Zeitzone gespeichert (z. B. 20261223).
public struct DayKey: Hashable, Comparable, Codable, Sendable, CustomStringConvertible {
    public let value: Int

    public init(value: Int) { self.value = value }

    public init(_ date: Date, calendar: Calendar = .tonus) {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        value = (c.year ?? 0) * 10_000 + (c.month ?? 0) * 100 + (c.day ?? 0)
    }

    public init(from decoder: Decoder) throws {
        value = try decoder.singleValueContainer().decode(Int.self)
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(value)
    }

    public static func < (lhs: DayKey, rhs: DayKey) -> Bool { lhs.value < rhs.value }

    public static func today(calendar: Calendar = .tonus) -> DayKey { DayKey(Date(), calendar: calendar) }

    /// Mittag des Tages: vermeidet Fehler an Tagen mit Zeitumstellung.
    public func date(calendar: Calendar = .tonus) -> Date {
        var c = DateComponents()
        c.year = value / 10_000
        c.month = value / 100 % 100
        c.day = value % 100
        c.hour = 12
        return calendar.date(from: c) ?? Date(timeIntervalSince1970: 0)
    }

    public func adding(days: Int, calendar: Calendar = .tonus) -> DayKey {
        DayKey(calendar.date(byAdding: .day, value: days, to: date(calendar: calendar)) ?? date(calendar: calendar), calendar: calendar)
    }

    public func days(until other: DayKey, calendar: Calendar = .tonus) -> Int {
        Int((other.date(calendar: calendar).timeIntervalSince(date(calendar: calendar)) / 86_400).rounded())
    }

    /// Montag = 1 … Sonntag = 7.
    public func weekday(calendar: Calendar = .tonus) -> Int {
        (calendar.component(.weekday, from: date(calendar: calendar)) + 5) % 7 + 1
    }

    /// Montag der Woche, in der dieser Tag liegt.
    public func startOfWeek(calendar: Calendar = .tonus) -> DayKey {
        adding(days: 1 - weekday(calendar: calendar), calendar: calendar)
    }

    public var description: String {
        String(format: "%04d-%02d-%02d", value / 10_000, value / 100 % 100, value % 100)
    }

    public static func range(from start: DayKey, to end: DayKey) -> [DayKey] {
        guard start <= end else { return [] }
        var days = [start]
        while let last = days.last, last < end { days.append(last.adding(days: 1)) }
        return days
    }
}

public extension Calendar {
    /// Gregorianischer Kalender in der Zeitzone des Geräts, Wochenbeginn Montag.
    static let tonus: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .autoupdatingCurrent
        calendar.locale = Locale(identifier: "de_DE")
        calendar.firstWeekday = 2
        calendar.minimumDaysInFirstWeek = 4
        return calendar
    }()
}
