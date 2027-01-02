import Foundation
import SwiftData
import SwiftUI

/// An everyday cost that is neither a night nor the van: groceries, a ferry, laundry…
@Model
final class Expense {
    var date: Date = Date.now
    var categoryRaw: String = ExpenseCategory.other.rawValue
    /// NZD.
    var cost: Double = 0
    var title: String = ""
    var notes: String = ""
    var createdAt: Date = Date.now

    init(
        date: Date = .now,
        category: ExpenseCategory = .groceries,
        cost: Double = 0,
        title: String = "",
        notes: String = ""
    ) {
        self.date = date
        self.categoryRaw = category.rawValue
        self.cost = cost
        self.title = title
        self.notes = notes
        self.createdAt = .now
    }

    var category: ExpenseCategory {
        get { ExpenseCategory(rawValue: categoryRaw) ?? .other }
        set { categoryRaw = newValue.rawValue }
    }

    var day: Date { Calendar.current.startOfDay(for: date) }

    var displayTitle: String { title.isEmpty ? category.label : title }
}

/// The raw values are stored in logbooks and backups: don't rename them.
enum ExpenseCategory: String, CaseIterable, Identifiable, Codable {
    case groceries, eatingOut, transport, activities, gas, laundry, other

    var id: String { rawValue }

    var label: String {
        switch self {
        case .groceries: String(localized: "Groceries")
        case .eatingOut: String(localized: "Eating out")
        case .transport: String(localized: "Ferry & transport")
        case .activities: String(localized: "Activities")
        case .gas: String(localized: "Gas bottle")
        case .laundry: String(localized: "Laundry & showers")
        case .other: String(localized: "Other")
        }
    }

    var symbol: String {
        switch self {
        case .groceries: "cart.fill"
        case .eatingOut: "fork.knife"
        case .transport: "ferry.fill"
        case .activities: "figure.hiking"
        case .gas: "flame.fill"
        case .laundry: "washer.fill"
        case .other: "ellipsis.circle.fill"
        }
    }
}
