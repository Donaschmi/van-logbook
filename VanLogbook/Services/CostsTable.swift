import Foundation
import CoreTransferable
import UniformTypeIdentifiers

/// Every night and cost as a CSV table, for Numbers, Excel or Google Sheets.
/// A copy to work with, not a backup: it can't be restored.
struct CostsTable: Transferable {
    let data: Data

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .commaSeparatedText) { $0.data }
            .suggestedFileName("tiki-tour-costs.csv")
    }

    init(stays: [Stay], vanEntries: [VanEntry], expenses: [Expense], locale: Locale = .current) {
        // Spreadsheets in languages with a decimal comma expect semicolons between cells.
        let mark = locale.decimalSeparator ?? "."
        let separator = mark == "," ? ";" : ","

        func number(_ value: Double?, digits: Int = 2) -> String {
            guard let value else { return "" }
            return String(format: "%.\(digits)f", value).replacingOccurrences(of: ".", with: mark)
        }
        func text(_ value: String) -> String {
            // A note such as "- cold" would be read as a formula.
            let safe = value.first.map { "=+-@".contains($0) } == true ? " " + value : value
            guard safe.contains(where: { $0 == "\"" || $0.isNewline }) || safe.contains(separator) else { return safe }
            return "\"" + safe.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }

        var rows: [(date: Date, cells: [String])] = []
        for stay in stays {
            rows.append((stay.date, [String(localized: "Night"), text(stay.campType.label), text(stay.placeName), text(stay.region),
                                     number(stay.cost), "", "", "", text(stay.notes)]))
        }
        for entry in vanEntries {
            let name = [entry.title, entry.placeName].filter { !$0.isEmpty }.joined(separator: " · ")
            rows.append((entry.date, [String(localized: "Van"), text(entry.kind.label), text(name), "",
                                      number(entry.cost), entry.odometer.map(String.init) ?? "", number(entry.litres),
                                      number(entry.pricePerLitre, digits: 3), text(entry.notes)]))
        }
        for expense in expenses {
            rows.append((expense.date, [String(localized: "Everyday"), text(expense.category.label), text(expense.title), "",
                                        number(expense.cost), "", "", "", text(expense.notes)]))
        }

        let day = DateFormatter()
        day.locale = Locale(identifier: "en_US_POSIX")
        day.dateFormat = "yyyy-MM-dd"
        let header = [String(localized: "Date"), String(localized: "For"), String(localized: "Type"), String(localized: "Name"),
                      String(localized: "Region"), String(localized: "Cost (NZD)"), String(localized: "Odometer (km)"),
                      String(localized: "Litres"), String(localized: "Price per litre"), String(localized: "Notes")]
        let lines = [header.map(text)] + rows.sorted { $0.date < $1.date }.map { [day.string(from: $0.date)] + $0.cells }
        // The mark at the start tells Excel the file is UTF-8, so macrons and accents survive.
        let table = "\u{FEFF}" + lines.map { $0.joined(separator: separator) + "\r\n" }.joined()
        data = Data(table.utf8)
    }
}
