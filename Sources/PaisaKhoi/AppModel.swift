import AppKit
import ExpenseCore
import Observation
import ServiceManagement

/// What the popover is showing, plus the user's preferences.
@Observable
final class AppModel {
    enum Page: Hashable {
        case add, history, dashboard, settings
    }

    struct Toast: Identifiable {
        let id = UUID()
        let message: String
        var isError = false
        var undo: (() -> Void)?
    }

    enum HistoryRange: String, CaseIterable, Identifiable {
        case all = "All time"
        case today = "Today"
        case week = "This week"
        case month = "This month"
        case lastMonth = "Last month"

        var id: Self { self }

        func days(today: Day) -> ClosedRange<Day>? {
            switch self {
            case .all: nil
            case .today: today...today
            case .week: SpendingPeriod.week.days(containing: today)
            case .month: SpendingPeriod.month.days(containing: today)
            case .lastMonth: SpendingPeriod.month.days(containing: today, offset: -1)
            }
        }
    }

    private(set) var store: ExpenseStore
    private(set) var dataFile: URL

    private(set) var page = Page.add
    /// Set while an existing expense is being edited, on top of `page`.
    private(set) var editing: Expense?
    /// Kept here so a half-typed expense survives closing the popover.
    var draft = ExpenseDraft()
    var historySearch = ""
    var historyCategoryID: UUID?
    var historyRange = HistoryRange.all
    private(set) var toast: Toast?
    /// The current day, kept fresh because the app runs for weeks at a time.
    private(set) var today = Day(.now)
    /// Changes whenever the page's main text field should take the keyboard.
    private(set) var focusRequest = 0

    var currencyCode: String {
        didSet { UserDefaults.standard.set(currencyCode, forKey: "currencyCode") }
    }
    /// Shows `**` in place of every amount until the Mac's owner unlocks them.
    private(set) var amountsHidden = UserDefaults.standard.bool(forKey: "amountsHidden") {
        didSet { UserDefaults.standard.set(amountsHidden, forKey: "amountsHidden") }
    }
    private(set) var hotKeyEnabled: Bool
    private(set) var launchesAtLogin = SMAppService.mainApp.status == .enabled

    @ObservationIgnored var closePopover: () -> Void = {}
    @ObservationIgnored var togglePopover: () -> Void = {}
    @ObservationIgnored var chooseDataFile: () -> Void = {}
    @ObservationIgnored var confirmOwner: (_ reason: String) async throws -> Bool = { _ in false }
    @ObservationIgnored private var isConfirmingOwner = false
    @ObservationIgnored private lazy var hotKey = HotKey { [weak self] in self?.togglePopover() }

    init(store: ExpenseStore, dataFile: URL) {
        self.store = store
        self.dataFile = dataFile
        let defaults = UserDefaults.standard
        currencyCode = defaults.string(forKey: "currencyCode") ?? Locale.current.currency?.identifier ?? "USD"
        hotKeyEnabled = defaults.object(forKey: "hotKeyEnabled") as? Bool ?? true
        if hotKeyEnabled { hotKeyEnabled = hotKey.register() }

        for name in [Notification.Name.NSCalendarDayChanged, .NSSystemTimeZoneDidChange] {
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.today = Day(.now) }
            }
        }
    }

    // MARK: Navigation

    /// Every opening starts at a focused amount field, unless an edit is unfinished.
    func popoverWillOpen() {
        today = Day(.now)
        launchesAtLogin = SMAppService.mainApp.status == .enabled
        // An open edit shows its amount, which was unlocked for that moment only.
        if amountsHidden { editing = nil }
        if editing == nil { page = .add }
        focusRequest += 1
    }

    func open(_ page: Page) {
        editing = nil
        toast = nil
        self.page = page
        focusRequest += 1
    }

    func edit(_ expense: Expense) {
        toast = nil
        if amountsHidden {
            afterConfirmingOwner(reason: "edit this expense") { self.editing = expense }
        } else {
            editing = expense
        }
    }

    func endEditing() {
        editing = nil
        focusRequest += 1
    }

    // MARK: Hiding amounts

    /// An amount as it should appear on screen.
    func money(_ amount: Decimal) -> String {
        amountsHidden ? "**" : Money.format(amount, currencyCode)
    }

    /// Hiding is immediate, for when someone walks up. Showing needs the owner.
    func toggleAmounts() {
        if amountsHidden {
            afterConfirmingOwner(reason: "show your amounts") { self.amountsHidden = false }
        } else if DeviceOwner.canBeConfirmed {
            toast = nil // It may contain an amount.
            amountsHidden = true
        } else {
            show(Toast(message: "Set a password for this Mac first. You need it to show amounts again.", isError: true))
        }
    }

    private func afterConfirmingOwner(reason: String, _ action: @escaping () -> Void) {
        guard !isConfirmingOwner else { return }
        isConfirmingOwner = true
        let page = page
        Task {
            defer { isConfirmingOwner = false }
            do {
                let isConfirmed = try await confirmOwner(reason)
                open(page)
                if isConfirmed { action() }
            } catch {
                open(page)
                show(Toast(message: error.localizedDescription, isError: true))
            }
        }
    }

    // MARK: Expenses

    func category(for draft: ExpenseDraft) -> ExpenseCategory {
        draft.categoryID.map(store.category) ?? store.suggestedCategory(for: draft.note)
    }

    func amount(of draft: ExpenseDraft) -> Decimal? {
        AmountParser.parse(draft.amountText, fractionDigits: Money.fractionDigits(currencyCode))
    }

    func addDraft() {
        guard let amount = amount(of: draft) else { return }
        let expense = Expense(
            amount: amount,
            note: draft.trimmedNote,
            categoryID: category(for: draft).id,
            day: draft.day ?? Day(.now)
        )
        attempt {
            try store.add(expense)
            draft = ExpenseDraft()
            focusRequest += 1
            show(Toast(message: "Added \(describe(expense))") { [weak self] in
                self?.attempt { try self?.store.delete(expense) }
            })
        }
    }

    func saveEdit(of expense: Expense, with draft: ExpenseDraft) {
        guard let amount = amount(of: draft) else { return }
        var edited = expense
        edited.amount = amount
        edited.note = draft.trimmedNote
        edited.categoryID = category(for: draft).id
        edited.day = draft.day ?? Day(.now)
        attempt {
            try store.update(edited)
            endEditing()
        }
    }

    func delete(_ expense: Expense) {
        attempt {
            try store.delete(expense)
            if editing != nil { endEditing() }
            show(Toast(message: "Deleted \(describe(expense))") { [weak self] in
                self?.attempt { try self?.store.add(expense) }
            })
        }
    }

    private func describe(_ expense: Expense) -> String {
        let name = expense.note.isEmpty ? store.category(expense.categoryID).name : expense.note
        return "\(money(expense.amount)) · \(name)"
    }

    // MARK: Messages

    /// Runs a change and reports failure instead of losing it silently.
    @discardableResult
    func attempt(_ change: () throws -> Void) -> Bool {
        do {
            try change()
            return true
        } catch {
            show(Toast(message: error.localizedDescription, isError: true))
            return false
        }
    }

    func dismissToast() {
        toast = nil
    }

    private func show(_ toast: Toast) {
        self.toast = toast
    }

    // MARK: Data file

    /// Switches to the expenses at `url`, or moves the current ones there if
    /// there is no such file yet.
    func useDataFile(_ url: URL) {
        attempt {
            let previous = dataFile
            let isSwitch = FileManager.default.fileExists(atPath: url.path)
            store = isSwitch ? try ExpenseStore(url: url, mustExist: true) : try store.copy(to: url)
            dataFile = url
            DataFile.remember(url)

            // These may refer to categories the other file doesn't have.
            editing = nil
            draft.categoryID = nil
            historyCategoryID = nil

            if isSwitch {
                show(Toast(message: "Now using \(url.lastPathComponent)"))
            } else if !DataFile.isSame(previous, url),
                      (try? FileManager.default.trashItem(at: previous, resultingItemURL: nil)) != nil {
                show(Toast(message: "Moved. The old file is in the Trash."))
            } else {
                show(Toast(message: "Saved to \(url.lastPathComponent)"))
            }
        }
    }

    // MARK: Preferences

    func setHotKeyEnabled(_ enabled: Bool) {
        if enabled {
            hotKeyEnabled = hotKey.register()
            if !hotKeyEnabled {
                show(Toast(message: "Another app is already using \(HotKey.label).", isError: true))
            }
        } else {
            hotKey.unregister()
            hotKeyEnabled = false
        }
        UserDefaults.standard.set(hotKeyEnabled, forKey: "hotKeyEnabled")
    }

    func setLaunchesAtLogin(_ enabled: Bool) {
        attempt {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        }
        let status = SMAppService.mainApp.status
        launchesAtLogin = status == .enabled
        if enabled, status == .requiresApproval {
            SMAppService.openSystemSettingsLoginItems()
        }
    }
}

/// The contents of the expense form.
struct ExpenseDraft: Equatable {
    var amountText = ""
    var note = ""
    /// `nil` until chosen by hand, which leaves it to the suggestion.
    var categoryID: UUID?
    /// `nil` means today, whenever the expense is saved.
    var day: Day?

    var trimmedNote: String { note.trimmingCharacters(in: .whitespacesAndNewlines) }

    init() {}

    init(_ expense: Expense) {
        amountText = expense.amount.formatted(.number.grouping(.never).precision(.fractionLength(0...4)))
        note = expense.note
        categoryID = expense.categoryID
        day = expense.day
    }
}
