import Foundation

/// Turns what someone types into an amount field into a `Decimal`.
///
/// Accepts currency symbols, grouping separators and either `.` or `,` as the
/// decimal mark. Anything ambiguous or malformed is rejected rather than
/// guessed at, because a misread separator is a 100x error.
public enum AmountParser {
    public static let maximum: Decimal = 999_999_999

    public static func parse(
        _ text: String,
        fractionDigits: Int = 2,
        locale: Locale = .current
    ) -> Decimal? {
        var cleaned = ""
        for character in text {
            if let digit = character.wholeNumberValue, (0...9).contains(digit) {
                cleaned.append(String(digit))
            } else if character == "." || character == "," {
                cleaned.append(character)
            } else if character == "٫" {
                cleaned.append(".")
            } else if character == "٬" {
                cleaned.append(",")
            } else if character.isWhitespace || character.isCurrencySymbol || "'’".contains(character) {
                continue
            } else {
                return nil
            }
        }

        let decimalMark = decimalMark(in: cleaned, locale: locale)
        var whole = Substring(cleaned)
        var fraction = Substring()
        if let decimalMark, let index = cleaned.lastIndex(of: decimalMark) {
            whole = cleaned[..<index]
            fraction = cleaned[cleaned.index(after: index)...]
        }

        guard fraction.count <= fractionDigits, fraction.allSatisfy(\.isNumber) else { return nil }
        guard !(whole.isEmpty && fraction.isEmpty) else { return nil }

        let groups = whole.split(omittingEmptySubsequences: false) { $0 == "." || $0 == "," }
        if groups.count > 1 {
            // Western (1,234,567) and Indian (12,34,567) grouping.
            guard (1...3).contains(groups.first!.count),
                  groups.last!.count == 3,
                  groups.dropFirst().dropLast().allSatisfy({ (2...3).contains($0.count) })
            else { return nil }
        }

        let number = "\(whole.isEmpty ? "0" : groups.joined()).\(fraction.isEmpty ? "0" : String(fraction))"
        guard let value = Decimal(string: number, locale: Locale(identifier: "en_US_POSIX")),
              value > 0, value <= maximum
        else { return nil }
        return value
    }

    private static func decimalMark(in text: String, locale: Locale) -> Character? {
        let marks = text.filter { $0 == "." || $0 == "," }
        guard let last = marks.last else { return nil }
        if Set(marks).count == 2 { return last }
        if marks.count > 1 { return nil }

        // One lone separator: "1,234" depends on the locale, "12,5" does not.
        let digitsAfter = text.distance(from: text.lastIndex(of: last)!, to: text.endIndex) - 1
        if digitsAfter == 3 {
            let localeMark = locale.decimalSeparator == "," ? "," : "."
            return String(last) == localeMark ? last : nil
        }
        return last
    }
}

private extension Character {
    var isCurrencySymbol: Bool {
        unicodeScalars.allSatisfy { $0.properties.generalCategory == .currencySymbol }
    }
}
