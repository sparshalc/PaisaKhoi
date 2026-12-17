import Foundation
import Observation

/// Source of truth for expenses and categories.
///
/// Everything is held in memory for instant filtering and summaries. Each
/// change is committed to SQLite before memory is updated, so what is on screen
/// is always already on disk.
@MainActor
@Observable
public final class ExpenseStore {
    /// Newest first.
    public private(set) var expenses: [Expense] = []
    /// In the order the user arranged them.
    public private(set) var categories: [ExpenseCategory] = []

    @ObservationIgnored private let database: Database

    /// Opens the expenses at `url`. A missing file is created, unless
    /// `mustExist` says that it going missing is a problem to report.
    public init(url: URL, mustExist: Bool = false) throws {
        if mustExist, !FileManager.default.fileExists(atPath: url.path) { throw DatabaseError.missing }
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        database = try Database(url: url)
        try migrate()
        try load()
    }

    /// Copies everything to a new file and opens it. The current file is untouched.
    ///
    /// Writes from memory rather than from the current file, so it also works
    /// as a rescue when that file has been moved or deleted.
    public func copy(to url: URL) throws -> ExpenseStore {
        guard !FileManager.default.fileExists(atPath: url.path) else { throw CocoaError(.fileWriteFileExists) }
        do {
            try ExpenseStore(url: url).replaceContents(with: self)
            // Read it back, since callers may go on to discard the original.
            let copy = try ExpenseStore(url: url, mustExist: true)
            guard Set(copy.expenses.map(\.id)) == Set(expenses.map(\.id)),
                  copy.categories == categories
            else { throw DatabaseError.incompleteCopy }
            return copy
        } catch {
            try? FileManager.default.removeItem(at: url)
            throw error
        }
    }

    // MARK: Expenses

    public func add(_ expense: Expense) throws {
        try insert(expense)
        expenses.append(expense)
        sortExpenses()
    }

    private func insert(_ expense: Expense) throws {
        try database.execute(
            "INSERT INTO expenses (id, amount, note, category_id, day, created_at) VALUES (?, ?, ?, ?, ?, ?)",
            [
                .text(expense.id.uuidString),
                .text("\(expense.amount)"),
                .text(expense.note),
                .text(expense.categoryID.uuidString),
                .integer(expense.day.key),
                .real(expense.createdAt.timeIntervalSince1970),
            ]
        )
    }

    public func update(_ expense: Expense) throws {
        guard let index = expenses.firstIndex(where: { $0.id == expense.id }) else { return }
        try database.execute(
            "UPDATE expenses SET amount = ?, note = ?, category_id = ?, day = ? WHERE id = ?",
            [
                .text("\(expense.amount)"),
                .text(expense.note),
                .text(expense.categoryID.uuidString),
                .integer(expense.day.key),
                .text(expense.id.uuidString),
            ]
        )
        expenses[index] = expense
        sortExpenses()
    }

    public func delete(_ expense: Expense) throws {
        try database.execute("DELETE FROM expenses WHERE id = ?", [.text(expense.id.uuidString)])
        expenses.removeAll { $0.id == expense.id }
    }

    // MARK: Categories

    /// Looks up a category, falling back to the catch-all.
    public func category(_ id: UUID) -> ExpenseCategory {
        categories.first { $0.id == id } ?? categories.first { !$0.isRemovable } ?? categories[0]
    }

    /// The category to preselect for a new expense: whatever was used last time
    /// for the same description, otherwise whatever was used most recently.
    public func suggestedCategory(for note: String) -> ExpenseCategory {
        let note = note.trimmingCharacters(in: .whitespacesAndNewlines)
        let newestFirst = expenses.sorted { $0.createdAt > $1.createdAt }
        let match = note.isEmpty ? nil : newestFirst.first {
            $0.note.compare(note, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
        }
        return (match ?? newestFirst.first).map { category($0.categoryID) } ?? categories[0]
    }

    /// Adds the category, or updates it if it already exists.
    public func save(_ category: ExpenseCategory) throws {
        let index = categories.firstIndex { $0.id == category.id }
        try write(category, position: index ?? categories.count)
        if let index {
            categories[index] = category
        } else {
            categories.append(category)
        }
    }

    /// Removes a category and files its expenses under the catch-all.
    public func delete(_ category: ExpenseCategory) throws {
        guard category.isRemovable else { return }
        try database.transaction {
            try database.execute(
                "UPDATE expenses SET category_id = ? WHERE category_id = ?",
                [.text(ExpenseCategory.othersID.uuidString), .text(category.id.uuidString)]
            )
            try database.execute("DELETE FROM categories WHERE id = ?", [.text(category.id.uuidString)])
        }
        for index in expenses.indices where expenses[index].categoryID == category.id {
            expenses[index].categoryID = ExpenseCategory.othersID
        }
        categories.removeAll { $0.id == category.id }
    }

    public func reorderCategories(_ reordered: [ExpenseCategory]) throws {
        try database.transaction {
            for (position, category) in reordered.enumerated() {
                try write(category, position: position)
            }
        }
        categories = reordered
    }

    // MARK: Storage

    private func replaceContents(with other: ExpenseStore) throws {
        try database.transaction {
            try database.execute("DELETE FROM expenses")
            try database.execute("DELETE FROM categories")
            for (position, category) in other.categories.enumerated() {
                try write(category, position: position)
            }
            for expense in other.expenses {
                try insert(expense)
            }
        }
        categories = other.categories
        expenses = other.expenses
    }

    private func write(_ category: ExpenseCategory, position: Int) throws {
        try database.execute(
            """
            INSERT INTO categories (id, name, symbol, color, position) VALUES (?, ?, ?, ?, ?)
            ON CONFLICT (id) DO UPDATE SET
                name = excluded.name, symbol = excluded.symbol,
                color = excluded.color, position = excluded.position
            """,
            [
                .text(category.id.uuidString),
                .text(category.name),
                .text(category.symbol),
                .integer(category.color),
                .integer(position),
            ]
        )
    }

    private func migrate() throws {
        let tables = try database.query("SELECT name FROM sqlite_master WHERE type = 'table'") { $0.text(0) }
        if !tables.isEmpty {
            // Any file can be chosen, so never add tables to someone else's.
            guard tables.contains("expenses"), tables.contains("categories") else { throw DatabaseError.foreignFile }
            let version = try database.query("PRAGMA user_version") { $0.integer(0) }.first ?? 0
            guard version <= 1 else { throw DatabaseError.newerVersion }
            return
        }

        try database.transaction {
            try database.execute(
                """
                CREATE TABLE categories (
                    id TEXT PRIMARY KEY,
                    name TEXT NOT NULL,
                    symbol TEXT NOT NULL,
                    color INTEGER NOT NULL,
                    position INTEGER NOT NULL
                )
                """
            )
            // Amounts are decimal text, never floating point.
            try database.execute(
                """
                CREATE TABLE expenses (
                    id TEXT PRIMARY KEY,
                    amount TEXT NOT NULL,
                    note TEXT NOT NULL,
                    category_id TEXT NOT NULL REFERENCES categories (id),
                    day INTEGER NOT NULL,
                    created_at REAL NOT NULL
                )
                """
            )
            for (position, category) in ExpenseCategory.defaults.enumerated() {
                try write(category, position: position)
            }
            try database.execute("PRAGMA user_version = 1")
        }
    }

    private func load() throws {
        categories = try database.query(
            "SELECT id, name, symbol, color FROM categories ORDER BY position, rowid"
        ) { row in
            guard let id = UUID(uuidString: row.text(0)) else { throw DatabaseError.unreadableRow("categories") }
            return ExpenseCategory(id: id, name: row.text(1), symbol: row.text(2), color: row.integer(3))
        }
        expenses = try database.query(
            "SELECT id, amount, note, category_id, day, created_at FROM expenses"
        ) { row in
            guard let id = UUID(uuidString: row.text(0)),
                  let amount = Decimal(string: row.text(1), locale: Locale(identifier: "en_US_POSIX")),
                  let categoryID = UUID(uuidString: row.text(3))
            else { throw DatabaseError.unreadableRow("expenses") }
            return Expense(
                id: id,
                amount: amount,
                note: row.text(2),
                categoryID: categoryID,
                day: Day(key: row.integer(4)),
                createdAt: Date(timeIntervalSince1970: row.real(5))
            )
        }
        sortExpenses()
    }

    private func sortExpenses() {
        expenses.sort { ($0.day, $0.createdAt) > ($1.day, $1.createdAt) }
    }
}
