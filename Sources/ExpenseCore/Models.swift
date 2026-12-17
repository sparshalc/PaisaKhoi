import Foundation

public struct Expense: Identifiable, Hashable, Sendable {
    public let id: UUID
    public var amount: Decimal
    public var note: String
    public var categoryID: UUID
    public var day: Day
    public let createdAt: Date

    public init(
        id: UUID = UUID(),
        amount: Decimal,
        note: String,
        categoryID: UUID,
        day: Day,
        createdAt: Date = .now
    ) {
        self.id = id
        self.amount = amount
        self.note = note
        self.categoryID = categoryID
        self.day = day
        self.createdAt = createdAt
    }
}

public struct ExpenseCategory: Identifiable, Hashable, Sendable {
    public let id: UUID
    public var name: String
    /// SF Symbol name.
    public var symbol: String
    /// Index into the app's category palette.
    public var color: Int

    public init(id: UUID = UUID(), name: String, symbol: String, color: Int) {
        self.id = id
        self.name = name
        self.symbol = symbol
        self.color = color
    }

    /// Catch-all that takes over the expenses of deleted categories, so it can
    /// be renamed but never removed.
    public static let othersID = UUID(uuidString: "00000000-0000-0000-0000-000000000006")!

    public var isRemovable: Bool { id != Self.othersID }

    static let defaults: [ExpenseCategory] = [
        .init(id: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!, name: "Food", symbol: "fork.knife", color: 0),
        .init(id: UUID(uuidString: "00000000-0000-0000-0000-000000000002")!, name: "Transportation", symbol: "car.fill", color: 1),
        .init(id: UUID(uuidString: "00000000-0000-0000-0000-000000000003")!, name: "Shopping", symbol: "bag.fill", color: 2),
        .init(id: UUID(uuidString: "00000000-0000-0000-0000-000000000004")!, name: "Bills", symbol: "doc.text.fill", color: 3),
        .init(id: UUID(uuidString: "00000000-0000-0000-0000-000000000005")!, name: "Entertainment", symbol: "popcorn.fill", color: 4),
        .init(id: othersID, name: "Others", symbol: "ellipsis.circle.fill", color: 8),
    ]
}
