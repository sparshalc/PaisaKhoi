import SwiftUI

struct RootView: View {
    static let size = CGSize(width: 340, height: 480)

    let model: AppModel

    var body: some View {
        VStack(spacing: 0) {
            if let expense = model.editing {
                EditExpenseView(model: model, expense: expense)
                    .id(expense.id)
            } else {
                header
                Divider()
                page.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .overlay(alignment: .bottom) { toast }
        .onExitCommand { model.closePopover() }
    }

    private var header: some View {
        HStack(spacing: 8) {
            Picker("Page", selection: Binding { model.page } set: { model.open($0) }) {
                Text("Add").tag(AppModel.Page.add)
                Text("History").tag(AppModel.Page.history)
                Text("Dashboard").tag(AppModel.Page.dashboard)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .help("Add ⌘N, History ⌘F, Dashboard ⌘D")

            Menu {
                Button("Settings…", systemImage: "gearshape") { model.open(.settings) }
                Button(
                    model.amountsHidden ? "Show Amounts…" : "Hide Amounts",
                    systemImage: model.amountsHidden ? "eye" : "eye.slash"
                ) { model.toggleAmounts() }
            } label: {
                Label("More", systemImage: "ellipsis")
                    .labelStyle(.iconOnly)
                    .frame(width: 26, height: 24)
                    .contentShape(.rect)
            }
            .labelStyle(.titleAndIcon)
            .menuStyle(.button)
            .buttonStyle(.plain)
            .menuIndicator(.hidden)
            .fixedSize()
            .help("Settings (⌘,), and hide or show amounts")
        }
        .padding(12)
    }

    @ViewBuilder private var page: some View {
        switch model.page {
        case .add: AddExpenseView(model: model)
        case .history: HistoryView(model: model)
        case .dashboard: DashboardView(model: model)
        case .settings: SettingsView(model: model)
        }
    }

    @ViewBuilder private var toast: some View {
        if let toast = model.toast {
            HStack(spacing: 8) {
                Image(systemName: toast.isError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                    .foregroundStyle(toast.isError ? .orange : .green)
                Text(toast.message)
                    .lineLimit(toast.isError ? 3 : 1)
                if let undo = toast.undo {
                    Button("Undo") {
                        model.dismissToast()
                        undo()
                    }
                    .buttonStyle(.link)
                }
            }
            .font(.callout)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(.regularMaterial, in: .capsule)
            .overlay { Capsule().strokeBorder(.separator) }
            .shadow(color: .black.opacity(0.15), radius: 6, y: 2)
            .padding(12)
            .task(id: toast.id) {
                AccessibilityNotification.Announcement(toast.message).post()
                try? await Task.sleep(for: .seconds(toast.isError ? 8 : 4))
                if !Task.isCancelled { model.dismissToast() }
            }
        }
    }
}
