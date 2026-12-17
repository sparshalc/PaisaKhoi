import ExpenseCore
import SwiftUI

struct HistoryView: View {
    @Bindable var model: AppModel
    @FocusState private var searchFocused: Bool

    private var isFiltered: Bool {
        !model.historySearch.isEmpty || model.historyCategoryID != nil || model.historyRange != .all
    }

    var body: some View {
        let store = model.store
        let matches = ExpenseFilter(
            search: model.historySearch,
            categoryID: model.historyCategoryID,
            days: model.historyRange.days(today: model.today),
            searchesAmounts: !model.amountsHidden
        ).apply(to: store.expenses, categories: store.categories)

        VStack(spacing: 0) {
            filters
            Divider()
            if matches.isEmpty {
                empty
            } else {
                list(matches)
                Divider()
                HStack {
                    Text("\(matches.count) expense\(matches.count == 1 ? "" : "s")")
                    Spacer()
                    Text(model.money(total(matches))).monospacedDigit()
                }
                .font(.callout)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
            }
        }
        .onAppear { searchFocused = true }
        .onChange(of: model.focusRequest) { searchFocused = true }
    }

    private var filters: some View {
        VStack(spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("Search", text: $model.historySearch)
                    .textFieldStyle(.plain)
                    .focused($searchFocused)
                if !model.historySearch.isEmpty {
                    Button("Clear search", systemImage: "xmark.circle.fill") { model.historySearch = "" }
                        .labelStyle(.iconOnly)
                        .buttonStyle(.plain)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(.quaternary.opacity(0.6), in: .rect(cornerRadius: 8))

            HStack(spacing: 8) {
                Picker("Category", selection: $model.historyCategoryID) {
                    Text("All categories").tag(UUID?.none)
                    Divider()
                    ForEach(model.store.categories) { category in
                        Label(category.name, systemImage: category.symbol).tag(Optional(category.id))
                    }
                }
                Picker("Dates", selection: $model.historyRange) {
                    ForEach(AppModel.HistoryRange.allCases) { Text($0.rawValue).tag($0) }
                }
            }
            .labelsHidden()
        }
        .padding(12)
    }

    private func list(_ matches: [Expense]) -> some View {
        // Already sorted by day, so grouping keeps newest first.
        let days = Dictionary(grouping: matches, by: \.day).sorted { $0.key > $1.key }
        return ScrollView {
            LazyVStack(alignment: .leading, spacing: 2) {
                ForEach(days, id: \.key) { day, expenses in
                    HStack {
                        Text(day.title(today: model.today))
                        Spacer()
                        Text(model.money(total(expenses))).monospacedDigit()
                    }
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                    .padding(.top, 10)
                    ForEach(expenses) { ExpenseRow(model: model, expense: $0) }
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 12)
        }
    }

    @ViewBuilder private var empty: some View {
        if isFiltered {
            ContentUnavailableView {
                Label("No matches", systemImage: "magnifyingglass")
            } description: {
                Text("No expenses fit this search and these filters.")
            } actions: {
                Button("Clear filters") {
                    model.historySearch = ""
                    model.historyCategoryID = nil
                    model.historyRange = .all
                }
            }
        } else {
            ContentUnavailableView {
                Label("No expenses yet", systemImage: "tray")
            } description: {
                Text("Expenses you add show up here.")
            } actions: {
                Button("Add an expense") { model.open(.add) }
            }
        }
    }

    private func total(_ expenses: [Expense]) -> Decimal {
        expenses.reduce(0) { $0 + $1.amount }
    }
}
