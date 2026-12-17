import ExpenseCore
import SwiftUI

enum Money {
    static func format(_ amount: Decimal, _ currencyCode: String) -> String {
        amount.formatted(.currency(code: currencyCode))
    }

    /// The amount without its currency, where space is tight.
    static func formatPlain(_ amount: Decimal, _ currencyCode: String, wholeOnly: Bool = false) -> String {
        amount.formatted(.number.precision(.fractionLength(wholeOnly ? 0 : fractionDigits(currencyCode))))
    }

    /// Short form for chart axes and tight spaces, such as 1.2K.
    static func formatCompact(_ amount: Double) -> String {
        amount.formatted(.number.notation(.compactName).precision(.fractionLength(0...1)))
    }

    static func symbol(_ currencyCode: String) -> String {
        formatter(currencyCode).currencySymbol
    }

    static func fractionDigits(_ currencyCode: String) -> Int {
        formatter(currencyCode).maximumFractionDigits
    }

    private static func formatter(_ currencyCode: String) -> NumberFormatter {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = currencyCode
        return formatter
    }
}

extension Day {
    /// "Today", "Yesterday", or a date with the year only when it isn't this one.
    func title(today: Day) -> String {
        if self == today { return "Today" }
        if self == today.adding(days: -1) { return "Yesterday" }
        let style = Date.FormatStyle.dateTime.weekday(.abbreviated).month(.abbreviated).day()
        return date().formatted(key / 10_000 == today.key / 10_000 ? style : style.year())
    }
}

/// Colors a category can have. The order keeps neighbors distinguishable with
/// color vision deficiencies; each has its own light and dark variant.
enum CategoryPalette {
    static let names = ["Blue", "Orange", "Teal", "Yellow", "Pink", "Green", "Purple", "Red", "Gray"]

    static func color(_ index: Int) -> Color {
        colors[min(max(index, 0), colors.count - 1)]
    }

    /// For chart bars that aren't the focus. Opaque, so gridlines stay behind them.
    static let mutedBar = dynamic(light: 0xB2B2B7, dark: 0x7A7A80)

    private static let colors: [Color] = [
        dynamic(light: 0x257DE0, dark: 0x338CED),
        dynamic(light: 0xF47230, dark: 0xE76624),
        dynamic(light: 0x00B894, dark: 0x00A888),
        dynamic(light: 0xF2A600, dark: 0xD28E05),
        dynamic(light: 0xEE7FAC, dark: 0xE24D8B),
        dynamic(light: 0x008A17, dark: 0x0AAC23),
        dynamic(light: 0x6A4CE2, dark: 0x9887EF),
        dynamic(light: 0xEC4647, dark: 0xEB6263),
        dynamic(light: 0x7C7C80, dark: 0x98989D),
    ]

    private static func dynamic(light: Int, dark: Int) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let hex = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
            return NSColor(
                srgbRed: CGFloat(hex >> 16 & 0xFF) / 255,
                green: CGFloat(hex >> 8 & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255,
                alpha: 1
            )
        })
    }
}

extension ExpenseCategory {
    var tint: Color { CategoryPalette.color(color) }
}
