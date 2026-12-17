import Foundation

/// A calendar day with no time or time zone attached.
///
/// Expenses are filed under a day rather than an instant, so one recorded on
/// the 5th stays on the 5th after the Mac changes time zone.
public struct Day: Hashable, Comparable, Sendable {
    /// The day as `yyyymmdd` in the Gregorian calendar. Also the stored form.
    public let key: Int

    public init(key: Int) {
        self.key = key
    }

    public init(_ date: Date, calendar: Calendar = .current) {
        let parts = Self.gregorian(matching: calendar).dateComponents([.year, .month, .day], from: date)
        key = parts.year! * 10_000 + parts.month! * 100 + parts.day!
    }

    /// The first moment of the day in the given calendar's time zone.
    public func date(in calendar: Calendar = .current) -> Date {
        let parts = DateComponents(year: key / 10_000, month: key / 100 % 100, day: key % 100)
        return Self.gregorian(matching: calendar).date(from: parts)!
    }

    public func adding(days: Int, calendar: Calendar = .current) -> Day {
        Day(calendar.date(byAdding: .day, value: days, to: date(in: calendar))!, calendar: calendar)
    }

    public func days(since other: Day, calendar: Calendar = .current) -> Int {
        calendar.dateComponents([.day], from: other.date(in: calendar), to: date(in: calendar)).day!
    }

    public static func < (lhs: Day, rhs: Day) -> Bool {
        lhs.key < rhs.key
    }

    private static func gregorian(matching calendar: Calendar) -> Calendar {
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        return gregorian
    }
}
