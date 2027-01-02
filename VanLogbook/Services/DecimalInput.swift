import Foundation

/// For typed prices and litres. Accepts both a comma and a point as the decimal
/// mark: the keypad's key and the phone's language don't always agree, and the
/// standard number format then drops the value without a word.
struct DecimalInput: ParseableFormatStyle {
    var maxFractionDigits = 2

    func format(_ value: Double) -> String {
        // No thousands separator, so any mark in the field is the decimal one.
        value.formatted(.number.grouping(.never).precision(.fractionLength(0...maxFractionDigits)))
    }

    var parseStrategy: Strategy { Strategy() }

    struct Strategy: ParseStrategy {
        func parse(_ text: String) throws -> Double {
            let plain = text.filter { !$0.isWhitespace }.replacingOccurrences(of: ",", with: ".")
            guard plain.allSatisfy({ $0.isNumber || $0 == "." }), let value = Double(plain) else {
                throw CocoaError(.formatting)
            }
            return value
        }
    }
}
