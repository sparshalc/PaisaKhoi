import ExpenseCore
import SwiftUI

struct AddExpenseView: View {
    @Bindable var model: AppModel

    private var recent: [Expense] {
        Array(model.store.expenses.sorted { $0.createdAt > $1.createdAt }.prefix(3))
    }

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 12) {
                ExpenseForm(model: model, draft: $model.draft)

                Button { model.addDraft() } label: {
                    Text("Add Expense").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .keyboardShortcut(.defaultAction)
                .disabled(model.amount(of: model.draft) == nil)
            }
            .padding(16)

            // Takes whatever height the category chips leave over.
            ScrollView {
                if !recent.isEmpty {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Recent")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
                        ForEach(recent) { expense in
                            ExpenseRow(model: model, expense: expense, showsDay: true)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 12)
                }
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }
}

struct EditExpenseView: View {
    let model: AppModel
    let expense: Expense
    @State private var draft: ExpenseDraft

    init(model: AppModel, expense: Expense) {
        self.model = model
        self.expense = expense
        _draft = State(initialValue: ExpenseDraft(expense))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Edit Expense").font(.headline)
            ExpenseForm(model: model, draft: $draft)
            Spacer()
            HStack {
                Button("Delete", role: .destructive) { model.delete(expense) }
                Spacer()
                Button("Cancel") { model.endEditing() }
                    .keyboardShortcut(.cancelAction)
                Button("Save") { model.saveEdit(of: expense, with: draft) }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
                    .disabled(model.amount(of: draft) == nil)
            }
        }
        .padding(16)
        // Esc in a text field would otherwise close the whole popover.
        .onExitCommand { model.endEditing() }
    }
}

/// One expense in a list. Click to edit, right-click for more.
struct ExpenseRow: View {
    let model: AppModel
    let expense: Expense
    var showsDay = false
    @State private var isHovered = false

    var body: some View {
        let category = model.store.category(expense.categoryID)
        let title = expense.note.isEmpty ? category.name : expense.note
        let details = [
            expense.note.isEmpty ? nil : category.name,
            showsDay ? expense.day.title(today: model.today) : nil,
        ].compactMap(\.self).joined(separator: " · ")

        Button { model.edit(expense) } label: {
            HStack(spacing: 10) {
                CategoryIcon(category: category)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).lineLimit(1)
                    if !details.isEmpty {
                        Text(details)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 8)
                Text(Money.format(expense.amount, model.currencyCode))
                    .monospacedDigit()
                    .layoutPriority(1)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(isHovered ? AnyShapeStyle(.quaternary.opacity(0.6)) : AnyShapeStyle(.clear), in: .rect(cornerRadius: 8))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .padding(.horizontal, -8)
        .onHover { isHovered = $0 }
        .help("Click to edit")
        .contextMenu {
            Button("Edit…") { model.edit(expense) }
            Button("Delete", role: .destructive) { model.delete(expense) }
        }
    }
}

struct CategoryIcon: View {
    let category: ExpenseCategory

    var body: some View {
        Image(systemName: category.symbol)
            .font(.system(size: 12))
            .foregroundStyle(category.tint)
            .frame(width: 26, height: 26)
            .background(category.tint.opacity(0.16), in: .rect(cornerRadius: 7))
            .accessibilityHidden(true)
    }
}
