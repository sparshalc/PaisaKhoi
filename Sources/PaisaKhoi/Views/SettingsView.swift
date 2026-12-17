import AppKit
import ExpenseCore
import SwiftUI

struct SettingsView: View {
    @Bindable var model: AppModel
    @State private var editedCategory: ExpenseCategory?

    var body: some View {
        if let editedCategory {
            CategoryEditor(model: model, category: editedCategory) { self.editedCategory = nil }
                .id(editedCategory.id)
        } else {
            list
        }
    }

    private var list: some View {
        VStack(spacing: 0) {
            List {
                HStack {
                    Text("Currency")
                    Spacer()
                    Picker("Currency", selection: $model.currencyCode) {
                        ForEach(Self.currencies, id: \.code) { Text($0.name).tag($0.code) }
                    }
                    .labelsHidden()
                    .frame(maxWidth: 190)
                }
                .help("Changes how amounts are shown. Existing amounts aren’t converted.")
                toggle("Open at login", isOn: model.launchesAtLogin, set: model.setLaunchesAtLogin)
                toggle("Open with \(HotKey.label)", isOn: model.hotKeyEnabled, set: model.setHotKeyEnabled)
                heading("Expenses file")
                HStack(spacing: 8) {
                    Text((model.dataFile.path as NSString).abbreviatingWithTildeInPath)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .help(model.dataFile.path)
                    Spacer(minLength: 0)
                    Button("Show in Finder", systemImage: "folder") {
                        NSWorkspace.shared.activateFileViewerSelecting([model.dataFile])
                    }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                    .help("Show in Finder")
                    Button("Change…") { model.chooseDataFile() }
                }
                heading("Categories")
                let categories = model.store.categories
                ForEach(Array(categories.enumerated()), id: \.element.id) { index, category in
                    HStack(spacing: 10) {
                        Button { editedCategory = category } label: {
                            HStack(spacing: 10) {
                                CategoryIcon(category: category)
                                Text(category.name).lineLimit(1)
                                Spacer()
                            }
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        // Outside the button, which would swallow the drag.
                        Image(systemName: "line.3.horizontal")
                            .foregroundStyle(.tertiary)
                            .help("Drag to reorder")
                            .accessibilityHidden(true)
                    }
                    .contextMenu {
                        Button("Edit…") { editedCategory = category }
                        Divider()
                        Button("Move Up") { move([index], to: index - 1) }
                            .disabled(index == 0)
                        Button("Move Down") { move([index], to: index + 2) }
                            .disabled(index == categories.count - 1)
                    }
                }
                .onMove(perform: move)
            }
            .listStyle(.inset)
            .scrollContentBackground(.hidden)

            Divider()
            HStack {
                Button("Add Category", systemImage: "plus") {
                    editedCategory = ExpenseCategory(
                        name: "",
                        symbol: CategoryEditor.symbols[0],
                        color: model.store.categories.count % CategoryPalette.names.count
                    )
                }
                Spacer()
                Button("Quit") { NSApp.terminate(nil) }
            }
            .padding(12)
        }
    }

    private func move(_ source: IndexSet, to destination: Int) {
        var reordered = model.store.categories
        reordered.move(fromOffsets: source, toOffset: destination)
        model.attempt { try model.store.reorderCategories(reordered) }
    }

    // Plain rows, since section headers get an opaque bar that clashes with the popover.
    private func heading(_ title: String) -> some View {
        Text(title)
            .font(.caption.weight(.medium))
            .foregroundStyle(.secondary)
            .padding(.top, 12)
            .listRowSeparator(.hidden, edges: .top)
    }

    private func toggle(_ title: String, isOn: Bool, set: @escaping (Bool) -> Void) -> some View {
        HStack {
            Text(title)
            Spacer()
            Toggle(title, isOn: Binding { isOn } set: { set($0) })
                .toggleStyle(.switch)
                .controlSize(.small)
                .labelsHidden()
        }
    }

    private static let currencies: [(code: String, name: String)] = Locale.commonISOCurrencyCodes.map { code in
        (code, "\(code) – \(Locale.current.localizedString(forCurrencyCode: code) ?? code)")
    }
}

private struct CategoryEditor: View {
    let model: AppModel
    let close: () -> Void
    @State private var category: ExpenseCategory
    @State private var confirmsDelete = false
    @FocusState private var nameFocused: Bool

    init(model: AppModel, category: ExpenseCategory, close: @escaping () -> Void) {
        self.model = model
        self.close = close
        _category = State(initialValue: category)
    }

    private var isNew: Bool { !model.store.categories.contains { $0.id == category.id } }
    private var trimmedName: String { category.name.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var isDuplicate: Bool {
        model.store.categories.contains {
            $0.id != category.id && $0.name.localizedCaseInsensitiveCompare(trimmedName) == .orderedSame
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                CategoryIcon(category: category)
                TextField("Name", text: $category.name)
                    .textFieldStyle(.roundedBorder)
                    .controlSize(.large)
                    .focused($nameFocused)
            }
            if isDuplicate {
                Text("You already have a category with this name.")
                    .font(.caption)
                    .foregroundStyle(.red)
            }

            HStack(spacing: 8) {
                ForEach(CategoryPalette.names.indices, id: \.self) { index in
                    Button { category.color = index } label: {
                        Circle()
                            .fill(CategoryPalette.color(index))
                            .frame(width: 20, height: 20)
                            .padding(3)
                            .overlay {
                                Circle().strokeBorder(category.color == index ? Color.primary : .clear, lineWidth: 1.5)
                            }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(CategoryPalette.names[index])
                    .accessibilityAddTraits(category.color == index ? .isSelected : [])
                }
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 8), spacing: 4) {
                ForEach(Self.symbols, id: \.self) { symbol in
                    let isSelected = category.symbol == symbol
                    Button { category.symbol = symbol } label: {
                        Image(systemName: symbol)
                            .font(.system(size: 14))
                            .foregroundStyle(isSelected ? AnyShapeStyle(category.tint) : AnyShapeStyle(.secondary))
                            .frame(maxWidth: .infinity, minHeight: 32)
                            .background(isSelected ? category.tint.opacity(0.18) : .clear, in: .rect(cornerRadius: 7))
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }

            Spacer()
            if confirmsDelete { deleteConfirmation } else { actions }
        }
        .padding(16)
        .onAppear { nameFocused = true }
        .onExitCommand { confirmsDelete ? confirmsDelete = false : close() }
    }

    private var actions: some View {
        HStack {
            if !isNew, category.isRemovable {
                Button("Delete", role: .destructive) { confirmsDelete = true }
            }
            Spacer()
            Button("Cancel", action: close)
                .keyboardShortcut(.cancelAction)
            Button(isNew ? "Add" : "Save") {
                var saved = category
                saved.name = trimmedName
                if model.attempt({ try model.store.save(saved) }) { close() }
            }
            .buttonStyle(.borderedProminent)
            .keyboardShortcut(.defaultAction)
            .disabled(trimmedName.isEmpty || isDuplicate)
        }
    }

    // Inline, because an alert would close the popover underneath it.
    private var deleteConfirmation: some View {
        let count = model.store.expenses.count { $0.categoryID == category.id }
        let others = model.store.category(ExpenseCategory.othersID).name
        return VStack(alignment: .leading, spacing: 10) {
            Text(
                count == 0
                    ? "Delete this category?"
                    : "Delete this category? Its \(count) expense\(count == 1 ? "" : "s") will move to \(others)."
            )
            .fixedSize(horizontal: false, vertical: true)
            HStack {
                Spacer()
                Button("Cancel") { confirmsDelete = false }
                    .keyboardShortcut(.cancelAction)
                Button("Delete", role: .destructive) {
                    if model.attempt({ try model.store.delete(category) }) {
                        if model.historyCategoryID == category.id { model.historyCategoryID = nil }
                        if model.draft.categoryID == category.id { model.draft.categoryID = nil }
                        close()
                    }
                }
            }
        }
    }

    static let symbols = [
        "tag.fill", "fork.knife", "cup.and.saucer.fill", "cart.fill", "bag.fill", "tshirt.fill", "gift.fill", "pawprint.fill",
        "car.fill", "tram.fill", "bicycle", "airplane", "fuelpump.fill", "house.fill", "bolt.fill", "wifi",
        "phone.fill", "doc.text.fill", "creditcard.fill", "banknote.fill", "briefcase.fill", "heart.fill", "cross.case.fill", "pills.fill",
        "dumbbell.fill", "book.fill", "graduationcap.fill", "gamecontroller.fill", "popcorn.fill", "music.note", "scissors", "ellipsis.circle.fill",
    ]
}
