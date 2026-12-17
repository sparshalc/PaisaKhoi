import Foundation

public enum SpendingPeriod: String, CaseIterable, Identifiable, Sendable {
    case day, week, month

    public var id: Self { self }

    private var component: Calendar.Component {
        switch self {
        case .day: .day
        case .week: .weekOfYear
        case .month: .month
        }
    }

    /// The days of the period containing `day`, or of one `offset` periods away.
    public func days(containing day: Day, offset: Int = 0, calendar: Calendar = .current) -> ClosedRange<Day> {
        let current = calendar.dateInterval(of: component, for: day.date(in: calendar))!
        let shifted = calendar.date(byAdding: component, value: offset, to: current.start)!
        let interval = calendar.dateInterval(of: component, for: shifted)!
        let last = calendar.date(byAdding: .day, value: -1, to: interval.end)!
        return Day(interval.start, calendar: calendar)...Day(last, calendar: calendar)
    }
}

/// Spending totals as seen from a particular day.
public struct SpendingReport {
    public struct Bucket: Identifiable, Equatable, Sendable {
        public let days: ClosedRange<Day>
        public let total: Decimal
        public var id: Int { days.lowerBound.key }
    }

    public struct CategoryTotal: Identifiable, Equatable, Sendable {
        public let categoryID: UUID
        public let total: Decimal
        public var id: UUID { categoryID }
    }

    private let expenses: [Expense]
    private let today: Day
    private let calendar: Calendar

    public init(expenses: [Expense], today: Day, calendar: Calendar = .current) {
        self.expenses = expenses
        self.today = today
        self.calendar = calendar
    }

    public func total(_ period: SpendingPeriod) -> Decimal {
        total(in: period.days(containing: today, calendar: calendar))
    }

    /// The previous period up to the same point, so that a week in progress is
    /// compared with the same number of days of last week, not all of it.
    public func previousTotalToDate(_ period: SpendingPeriod) -> Decimal {
        let current = period.days(containing: today, calendar: calendar)
        let previous = period.days(containing: today, offset: -1, calendar: calendar)
        let elapsed = today.days(since: current.lowerBound, calendar: calendar)
        let end = min(previous.lowerBound.adding(days: elapsed, calendar: calendar), previous.upperBound)
        return total(in: previous.lowerBound...end)
    }

    /// Totals for the last `count` periods, oldest first, ending with the current one.
    public func history(_ period: SpendingPeriod, count: Int) -> [Bucket] {
        (0..<count).reversed().map { age in
            let days = period.days(containing: today, offset: -age, calendar: calendar)
            return Bucket(days: days, total: total(in: days))
        }
    }

    /// Spending per category in the current period, largest first.
    public func breakdown(_ period: SpendingPeriod) -> [CategoryTotal] {
        let days = period.days(containing: today, calendar: calendar)
        var totals: [UUID: Decimal] = [:]
        for expense in expenses where days.contains(expense.day) {
            totals[expense.categoryID, default: 0] += expense.amount
        }
        return totals
            .map { CategoryTotal(categoryID: $0.key, total: $0.value) }
            .sorted { ($0.total, $1.categoryID.uuidString) > ($1.total, $0.categoryID.uuidString) }
    }

    private func total(in days: ClosedRange<Day>) -> Decimal {
        expenses.reduce(0) { days.contains($1.day) ? $0 + $1.amount : $0 }
    }
}

public struct ExpenseFilter: Equatable, Sendable {
    public var search = ""
    public var categoryID: UUID?
    public var days: ClosedRange<Day>?
    /// Off while amounts are hidden, since a match would give the amount away.
    public var searchesAmounts = true

    public init(
        search: String = "",
        categoryID: UUID? = nil,
        days: ClosedRange<Day>? = nil,
        searchesAmounts: Bool = true
    ) {
        self.search = search
        self.categoryID = categoryID
        self.days = days
        self.searchesAmounts = searchesAmounts
    }

    /// Keeps expenses whose description, category or amount contains every
    /// word of the search, within the chosen category and days.
    public func apply(to expenses: [Expense], categories: [ExpenseCategory]) -> [Expense] {
        let words = search.split(whereSeparator: \.isWhitespace)
        let names = Dictionary(uniqueKeysWithValues: categories.map { ($0.id, $0.name) })
        return expenses.filter { expense in
            if let categoryID, expense.categoryID != categoryID { return false }
            if let days, !days.contains(expense.day) { return false }
            return words.allSatisfy { word in
                expense.note.localizedStandardContains(word)
                    || names[expense.categoryID, default: ""].localizedStandardContains(word)
                    || (searchesAmounts && "\(expense.amount)".contains(word))
            }
        }
    }
}
