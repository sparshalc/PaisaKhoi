import ExpenseCore
import SwiftUI

/// The amount, description, category and date fields, shared by adding and editing.
struct ExpenseForm: View {
    let model: AppModel
    @Binding var draft: ExpenseDraft
    @FocusState private var amountFocused: Bool

    private var isAmountInvalid: Bool {
        !draft.amountText.isEmpty && model.amount(of: draft) == nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(Money.symbol(model.currencyCode))
                    .font(.system(size: 22, weight: .medium, design: .rounded))
                    .foregroundStyle(.secondary)
                TextField("Amount", text: $draft.amountText, prompt: Text(verbatim: "0"))
                    .textFieldStyle(.plain)
                    .font(.system(size: 34, weight: .semibold, design: .rounded))
                    .focused($amountFocused)
                if isAmountInvalid {
                    Label("Check the amount", systemImage: "exclamationmark.circle.fill")
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }

            TextField("Description", text: $draft.note)
                .textFieldStyle(.roundedBorder)
                .controlSize(.large)

            CategoryPicker(
                categories: model.store.categories,
                selected: model.category(for: draft).id
            ) { draft.categoryID = $0 }

            HStack(spacing: 6) {
                dayButton("Today", model.today)
                dayButton("Yesterday", model.today.adding(days: -1))
                Spacer()
                DatePicker("Date", selection: date, in: ...Date.now, displayedComponents: .date)
                    .datePickerStyle(.compact)
                    .labelsHidden()
            }
        }
        .onAppear { amountFocused = true }
        .onChange(of: model.focusRequest) { amountFocused = true }
    }

    private var date: Binding<Date> {
        Binding {
            (draft.day ?? model.today).date()
        } set: {
            draft.day = Day($0)
        }
    }

    private func dayButton(_ title: String, _ day: Day) -> some View {
        let isSelected = (draft.day ?? model.today) == day
        return Button(title) { draft.day = day == model.today ? nil : day }
            .buttonStyle(ChipStyle(isSelected: isSelected, tint: .accentColor))
            .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// Category chips, the first nine reachable with ⌘1 to ⌘9.
private struct CategoryPicker: View {
    let categories: [ExpenseCategory]
    let selected: UUID
    let select: (UUID) -> Void

    var body: some View {
        // Scrolls only once there are more categories than fit.
        ViewThatFits(in: .vertical) {
            chips
            ScrollView { chips }
        }
        .frame(maxHeight: 130)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var chips: some View {
        FlowLayout(spacing: 6) {
            ForEach(Array(categories.enumerated()), id: \.element.id) { index, category in
                let isSelected = category.id == selected
                let button = Button { select(category.id) } label: {
                    HStack(spacing: 5) {
                        Image(systemName: category.symbol)
                            .foregroundStyle(category.tint)
                            .imageScale(.small)
                        Text(category.name).lineLimit(1)
                    }
                }
                .buttonStyle(ChipStyle(isSelected: isSelected, tint: category.tint))
                .accessibilityAddTraits(isSelected ? .isSelected : [])

                if index < 9 {
                    button
                        .keyboardShortcut(KeyEquivalent(Character("\(index + 1)")), modifiers: .command)
                        .help("\(category.name) (⌘\(index + 1))")
                } else {
                    button.help(category.name)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct ChipStyle: ButtonStyle {
    let isSelected: Bool
    let tint: Color

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.callout)
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(isSelected ? AnyShapeStyle(tint.opacity(0.22)) : AnyShapeStyle(.quaternary.opacity(0.6)), in: .capsule)
            .overlay { Capsule().strokeBorder(isSelected ? tint : .clear, lineWidth: 1.5) }
            .opacity(configuration.isPressed ? 0.6 : 1)
            .contentShape(.capsule)
    }
}

/// Lays views out left to right, wrapping onto new lines.
struct FlowLayout: Layout {
    let spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(subviews, width: proposal.width ?? .infinity).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (subview, frame) in zip(subviews, arrange(subviews, width: bounds.width).frames) {
            subview.place(
                at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                proposal: ProposedViewSize(frame.size)
            )
        }
    }

    private func arrange(_ subviews: Subviews, width: CGFloat) -> (frames: [CGRect], size: CGSize) {
        var frames: [CGRect] = []
        var origin = CGPoint.zero
        var lineHeight: CGFloat = 0
        var usedWidth: CGFloat = 0
        for subview in subviews {
            var size = subview.sizeThatFits(.unspecified)
            size.width = min(size.width, width)
            if origin.x > 0, origin.x + size.width > width {
                origin = CGPoint(x: 0, y: origin.y + lineHeight + spacing)
                lineHeight = 0
            }
            frames.append(CGRect(origin: origin, size: size))
            usedWidth = max(usedWidth, origin.x + size.width)
            lineHeight = max(lineHeight, size.height)
            origin.x += size.width + spacing
        }
        return (frames, CGSize(width: usedWidth, height: origin.y + lineHeight))
    }
}
