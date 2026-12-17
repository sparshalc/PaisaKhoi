import Foundation
import Testing
@testable import ExpenseCore

private let us = Locale(identifier: "en_US")
private let germany = Locale(identifier: "de_DE")

private func calendar(firstWeekday: Int = 1, timeZone: String = "America/New_York") -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: timeZone)!
    calendar.firstWeekday = firstWeekday
    return calendar
}

private func expense(_ amount: Decimal, _ day: Int, note: String = "", category: UUID = ExpenseCategory.othersID) -> Expense {
    Expense(amount: amount, note: note, categoryID: category, day: Day(key: day))
}

@Suite struct AmountParserTests {
    @Test(arguments: [
        ("12", "12"), ("12.5", "12.5"), ("12.50", "12.5"), (".5", "0.5"), ("12.", "12"),
        ("$12.50", "12.5"), (" 1,234.56 ", "1234.56"), ("1,234", "1234"), ("1,234,567", "1234567"),
        ("12,34,567", "1234567"), ("12,50", "12.5"), ("1.234,56", "1234.56"), ("1'234.50", "1234.5"),
        ("١٢٫٥", "12.5"),
    ])
    func acceptsUSInput(text: String, expected: String) {
        #expect(AmountParser.parse(text, locale: us) == Decimal(string: expected))
    }

    @Test(arguments: ["", " ", ".", "$", "0", "0.00", "-5", "abc", "12abc", "1.2.3", "1.234", "1234,567", "1,23,45", "12.345", "1000000000"])
    func rejectsUSInput(text: String) {
        #expect(AmountParser.parse(text, locale: us) == nil)
    }

    @Test func loneSeparatorBeforeThreeDigitsFollowsTheLocale() {
        #expect(AmountParser.parse("1.234", locale: germany) == 1234)
        #expect(AmountParser.parse("1,234", locale: germany) == nil)
        #expect(AmountParser.parse("12,50", locale: germany) == Decimal(string: "12.5"))
    }

    @Test func honoursCurrencyFractionDigits() {
        #expect(AmountParser.parse("500", fractionDigits: 0, locale: us) == 500)
        #expect(AmountParser.parse("500.5", fractionDigits: 0, locale: us) == nil)
        #expect(AmountParser.parse("1.234", fractionDigits: 3, locale: us) == Decimal(string: "1.234"))
    }
}

@Suite struct DayTests {
    @Test func sameInstantIsADifferentDayPerTimeZone() {
        let instant = Date(timeIntervalSince1970: 1_767_240_000) // 2026-01-01 04:00 UTC
        #expect(Day(instant, calendar: calendar()).key == 2025_12_31)
        #expect(Day(instant, calendar: calendar(timeZone: "UTC")).key == 2026_01_01)
    }

    @Test func roundTripsThroughDateInNonGregorianCalendar() {
        var buddhist = Calendar(identifier: .buddhist)
        buddhist.timeZone = TimeZone(identifier: "Asia/Bangkok")!
        let day = Day(key: 2026_02_28)
        #expect(Day(day.date(in: buddhist), calendar: buddhist) == day)
        #expect(day.adding(days: 1, calendar: buddhist).key == 2026_03_01)
    }
}

@Suite struct ReportTests {
    @Test func weekFollowsTheCalendarsFirstWeekday() {
        let thursday = Day(key: 2026_12_17)
        let sundayFirst = SpendingPeriod.week.days(containing: thursday, calendar: calendar(firstWeekday: 1))
        let mondayFirst = SpendingPeriod.week.days(containing: thursday, calendar: calendar(firstWeekday: 2))
        #expect(sundayFirst == Day(key: 2026_12_13)...Day(key: 2026_12_19))
        #expect(mondayFirst == Day(key: 2026_12_14)...Day(key: 2026_12_20))
    }

    @Test func monthOffsetsHandleShortMonths() {
        let days = SpendingPeriod.month.days(containing: Day(key: 2026_03_31), offset: -1, calendar: calendar())
        #expect(days == Day(key: 2026_02_01)...Day(key: 2026_02_28))
    }

    @Test func totalsCoverTodayThisWeekAndThisMonth() {
        let report = SpendingReport(
            expenses: [
                expense(5, 2026_12_17), expense(7, 2026_12_13), expense(11, 2026_12_12), expense(13, 2026_11_30),
            ],
            today: Day(key: 2026_12_17),
            calendar: calendar()
        )
        #expect(report.total(.day) == 5)
        #expect(report.total(.week) == 12)
        #expect(report.total(.month) == 23)
    }

    @Test func previousTotalStopsAtTheSamePoint() {
        let report = SpendingReport(
            expenses: [expense(3, 2026_11_01), expense(4, 2026_11_17), expense(100, 2026_11_18)],
            today: Day(key: 2026_12_17),
            calendar: calendar()
        )
        #expect(report.previousTotalToDate(.month) == 7)
    }

    @Test func previousTotalClampsToAShorterMonth() {
        let report = SpendingReport(
            expenses: [expense(3, 2026_02_28), expense(50, 2026_03_01)],
            today: Day(key: 2026_03_31),
            calendar: calendar()
        )
        #expect(report.previousTotalToDate(.month) == 3)
    }

    @Test func historyIsOldestFirstAndIncludesEmptyPeriods() {
        let report = SpendingReport(
            expenses: [expense(5, 2026_12_17), expense(2, 2026_12_15)],
            today: Day(key: 2026_12_17),
            calendar: calendar()
        )
        #expect(report.history(.day, count: 3).map(\.total) == [2, 0, 5])
    }

    @Test func breakdownSumsExactlyAndSortsBySize() {
        let food = UUID()
        let report = SpendingReport(
            expenses: [
                expense(Decimal(string: "0.1")!, 2026_12_17), expense(Decimal(string: "0.2")!, 2026_12_17),
                expense(4, 2026_12_17, category: food), expense(99, 2026_12_16, category: food),
            ],
            today: Day(key: 2026_12_17),
            calendar: calendar()
        )
        let breakdown = report.breakdown(.day)
        #expect(breakdown.map(\.categoryID) == [food, ExpenseCategory.othersID])
        #expect(breakdown.map(\.total) == [4, Decimal(string: "0.3")!])
    }
}

@Suite struct FilterTests {
    private let food = ExpenseCategory(name: "Food", symbol: "", color: 0)
    private let bills = ExpenseCategory(name: "Bills", symbol: "", color: 0)

    @Test func combinesSearchCategoryAndDays() {
        let all = [
            expense(Decimal(string: "4.5")!, 2026_12_17, note: "Café latte", category: food.id),
            expense(60, 2026_12_10, note: "Internet", category: bills.id),
        ]
        func matches(_ filter: ExpenseFilter) -> [String] {
            filter.apply(to: all, categories: [food, bills]).map(\.note)
        }
        #expect(matches(ExpenseFilter()).count == 2)
        #expect(matches(ExpenseFilter(search: "cafe")) == ["Café latte"])
        #expect(matches(ExpenseFilter(search: "bill 60")) == ["Internet"])
        #expect(matches(ExpenseFilter(search: "4.5")) == ["Café latte"])
        #expect(matches(ExpenseFilter(search: "4.5", searchesAmounts: false)) == [])
        #expect(matches(ExpenseFilter(search: "latte", categoryID: bills.id)) == [])
        #expect(matches(ExpenseFilter(days: Day(key: 2026_12_01)...Day(key: 2026_12_15))) == ["Internet"])
    }
}

@MainActor
@Suite struct StoreTests {
    private let url = FileManager.default.temporaryDirectory
        .appending(path: "ExpenseCoreTests-\(UUID().uuidString)/expenses.sqlite")

    @Test func expensesSurviveReopening() throws {
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        var kept = expense(Decimal(string: "19.99")!, 2026_12_17, note: "Naïve “quotes” ' ; 🍜")
        let removed = expense(5, 2026_12_16)
        do {
            let store = try ExpenseStore(url: url)
            #expect(store.categories.map(\.name) == ["Food", "Transportation", "Shopping", "Bills", "Entertainment", "Others"])
            try store.add(kept)
            try store.add(removed)
            kept.amount = Decimal(string: "20.01")!
            try store.update(kept)
            try store.delete(removed)
        }
        let reopened = try ExpenseStore(url: url)
        #expect(reopened.expenses.map(\.id) == [kept.id])
        #expect(reopened.expenses.first?.amount == kept.amount)
        #expect(reopened.expenses.first?.note == kept.note)
        #expect(reopened.expenses.first?.day == kept.day)
    }

    @Test func deletingACategoryMovesItsExpensesToOthers() throws {
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let store = try ExpenseStore(url: url)
        let pets = ExpenseCategory(name: "Pets", symbol: "pawprint.fill", color: 5)
        try store.save(pets)
        try store.add(expense(30, 2026_12_17, category: pets.id))
        try store.delete(pets)
        try store.delete(store.category(ExpenseCategory.othersID))

        let reopened = try ExpenseStore(url: url)
        #expect(reopened.expenses.first?.categoryID == ExpenseCategory.othersID)
        #expect(!reopened.categories.contains { $0.id == pets.id })
        #expect(reopened.categories.contains { $0.id == ExpenseCategory.othersID })
    }

    @Test func categoryEditsAndOrderPersist() throws {
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let store = try ExpenseStore(url: url)
        var first = store.categories[0]
        first.name = "Groceries"
        try store.save(first)
        try store.reorderCategories(store.categories.reversed())

        let reopened = try ExpenseStore(url: url)
        #expect(reopened.categories.map(\.name) == ["Others", "Entertainment", "Bills", "Shopping", "Transportation", "Groceries"])
    }

    @Test func suggestsCategoryFromDescriptionThenFromLastUse() throws {
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let store = try ExpenseStore(url: url)
        let (food, transportation) = (store.categories[0], store.categories[1])
        #expect(store.suggestedCategory(for: "") == food)
        try store.add(Expense(amount: 4, note: "Coffee", categoryID: food.id, day: Day(key: 2026_12_17), createdAt: .init(timeIntervalSince1970: 1)))
        try store.add(Expense(amount: 9, note: "Bus", categoryID: transportation.id, day: Day(key: 2026_12_01), createdAt: .init(timeIntervalSince1970: 2)))
        #expect(store.suggestedCategory(for: "coffee ") == food)
        #expect(store.suggestedCategory(for: "Something new") == transportation)
    }

    @Test func leavesAnUnreadableFileUntouched() throws {
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let contents = Data(repeating: 0x41, count: 4096)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try contents.write(to: url)
        #expect(throws: DatabaseError.self) { try ExpenseStore(url: url) }
        #expect(try Data(contentsOf: url) == contents)
    }

    @Test func copyHasEverythingAndLeavesTheOriginal() throws {
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let target = url.deletingLastPathComponent().appending(path: "It's a copy.sqlite")
        let store = try ExpenseStore(url: url)
        try store.save(ExpenseCategory(name: "Pets", symbol: "pawprint.fill", color: 5))
        try store.add(expense(Decimal(string: "19.99")!, 2026_12_17, note: "Vet", category: store.categories.last!.id))

        let copy = try store.copy(to: target)
        try copy.add(expense(5, 2026_12_17))
        #expect(throws: CocoaError.self) { try store.copy(to: target) }

        #expect(try ExpenseStore(url: url).expenses.map(\.note) == ["Vet"])
        let reopened = try ExpenseStore(url: target, mustExist: true)
        #expect(reopened.expenses.count == 2)
        #expect(reopened.categories.last?.name == "Pets")
    }

    @Test func reportsAMissingFileInsteadOfStartingOver() throws {
        #expect(throws: DatabaseError.self) { try ExpenseStore(url: url, mustExist: true) }
        #expect(!FileManager.default.fileExists(atPath: url.path))
    }

    @Test func leavesAnotherAppsDatabaseUntouched() throws {
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Database(url: url).execute("CREATE TABLE notes (body TEXT)")
        let before = try Data(contentsOf: url)
        #expect(throws: DatabaseError.self) { try ExpenseStore(url: url) }
        #expect(try Data(contentsOf: url) == before)
    }

    @Test func refusesToWriteAfterTheFileMovesAndCanStillCopyOut() throws {
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let folder = url.deletingLastPathComponent()
        let store = try ExpenseStore(url: url)
        try store.add(expense(1, 2026_12_17))
        try FileManager.default.moveItem(at: url, to: folder.appending(path: "moved.sqlite"))

        do {
            try store.add(expense(2, 2026_12_17))
            Issue.record("The write should have failed")
        } catch DatabaseError.moved {}
        #expect(store.expenses.count == 1)
        #expect(try store.copy(to: folder.appending(path: "rescued.sqlite")).expenses.count == 1)
    }

    @Test func refusesADatabaseFromANewerVersion() throws {
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        _ = try ExpenseStore(url: url)
        try Database(url: url).execute("PRAGMA user_version = 99")
        #expect(throws: DatabaseError.self) { try ExpenseStore(url: url) }
    }
}
