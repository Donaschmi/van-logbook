import SwiftUI
import SwiftData
import Charts

struct SpendView: View {
    @Query(sort: \Stay.date) private var stays: [Stay]
    @Query(sort: \VanEntry.date) private var vanEntries: [VanEntry]
    @State private var range: SpendRange = .all

    private static let nightsSeries = String(localized: "Nights")
    private static let vanSeries = String(localized: "Van")
    // Not the accent colour for nights: it's an orange too.
    private static let nightsColor = Color.indigo
    private static let vanColor = Color.orange

    enum SpendRange: String, CaseIterable, Identifiable {
        case week = "7 days", month = "30 days", all = "All"
        var id: String { rawValue }
        var label: String {
            switch self {
            case .week: String(localized: "7 days")
            case .month: String(localized: "30 days")
            case .all: String(localized: "All")
            }
        }
        var days: Int? {
            switch self {
            case .week: 7
            case .month: 30
            case .all: nil
            }
        }
    }

    struct DayTotal: Identifiable {
        let day: Date
        let category: String
        let total: Double
        var id: String { "\(day.timeIntervalSince1970)-\(category)" }
    }

    struct GroupTotal: Identifiable {
        let name: String
        let total: Double
        let nights: Int
        var isVan = false
        var countText: String { isVan ? Counted.entries(nights) : Counted.nights(nights) }
        var id: String { name }
        var average: Double { nights == 0 ? 0 : total / Double(nights) }
    }

    private var cutoff: Date {
        guard let days = range.days else { return .distantPast }
        let calendar = Calendar.current
        return calendar.date(byAdding: .day, value: -(days - 1), to: calendar.startOfDay(for: .now)) ?? .distantPast
    }

    private var filtered: [Stay] { stays.filter { $0.date >= cutoff } }
    private var filteredVan: [VanEntry] { vanEntries.filter { $0.date >= cutoff } }

    private var total: Double { filtered.reduce(0) { $0 + $1.cost } }
    private var vanTotal: Double { filteredVan.reduce(0) { $0 + $1.cost } }
    private var averagePerDay: Double {
        let days = Set(filtered.map(\.day)).union(filteredVan.map(\.day)).count
        return days == 0 ? 0 : (total + vanTotal) / Double(days)
    }
    private var averagePerNight: Double { filtered.isEmpty ? 0 : total / Double(filtered.count) }
    private var freeNights: Int { filtered.filter { $0.cost == 0 }.count }

    private var dayTotals: [DayTotal] {
        let nights = Dictionary(grouping: filtered, by: \.day)
            .map { DayTotal(day: $0.key, category: Self.nightsSeries, total: $0.value.reduce(0) { $0 + $1.cost }) }
        let van = Dictionary(grouping: filteredVan, by: \.day)
            .map { DayTotal(day: $0.key, category: Self.vanSeries, total: $0.value.reduce(0) { $0 + $1.cost }) }
        return (nights + van).sorted { $0.day < $1.day }
    }

    private var vanGroups: [GroupTotal] {
        Dictionary(grouping: filteredVan) { $0.kind.label }
            .map { GroupTotal(name: $0.key, total: $0.value.reduce(0) { $0 + $1.cost }, nights: $0.value.count, isVan: true) }
            .sorted { $0.total == $1.total ? $0.name < $1.name : $0.total > $1.total }
    }

    private func totals(by key: (Stay) -> String) -> [GroupTotal] {
        Dictionary(grouping: filtered, by: key)
            .map { GroupTotal(name: $0.key, total: $0.value.reduce(0) { $0 + $1.cost }, nights: $0.value.count) }
            .sorted { $0.total == $1.total ? $0.name < $1.name : $0.total > $1.total }
    }

    var body: some View {
        NavigationStack {
            Group {
                if stays.isEmpty && vanEntries.isEmpty {
                    ContentUnavailableView("No spending yet",
                                           systemImage: "chart.bar",
                                           description: Text("Costs from the nights and van expenses you log show up here."))
                } else {
                    ScrollView {
                        VStack(spacing: 16) {
                            Picker("Range", selection: $range) {
                                ForEach(SpendRange.allCases) { Text($0.label).tag($0) }
                            }
                            .pickerStyle(.segmented)

                            summary
                            if filtered.isEmpty && filteredVan.isEmpty {
                                Text("Nothing logged in this range.").foregroundStyle(.secondary).padding()
                            } else {
                                dailyCard
                                if !filtered.isEmpty {
                                    groupCard(title: "Nights by region", color: Self.nightsColor, groups: totals { $0.regionOrUnknown })
                                    groupCard(title: "Nights by type of spot", color: Self.nightsColor, groups: totals { $0.campType.label })
                                }
                                if !filteredVan.isEmpty {
                                    groupCard(title: "Van costs", color: Self.vanColor, groups: vanGroups)
                                }
                            }
                        }
                        .padding()
                    }
                    .background(Color(.systemGroupedBackground))
                }
            }
            .navigationTitle("Spend")
        }
    }

    private var summary: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
            StatTile(title: "Total", value: (total + vanTotal).formatted(.currency(code: "NZD")))
            StatTile(title: "Per day", value: averagePerDay.formatted(.currency(code: "NZD")))
            StatTile(title: "Nights", value: total.formatted(.currency(code: "NZD")))
            StatTile(title: "Van", value: vanTotal.formatted(.currency(code: "NZD")))
            StatTile(title: "Per night", value: averagePerNight.formatted(.currency(code: "NZD")))
            StatTile(title: "Free nights", value: String(localized: "\(freeNights) of \(filtered.count)"))
        }
    }

    private var dailyCard: some View {
        Card(title: "Per day") {
            if averagePerDay > 0 {
                Text("avg \(averagePerDay.formatted(.currency(code: "NZD"))) / day")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            Chart {
                ForEach(dayTotals) { day in
                    BarMark(
                        x: .value("Day", day.day, unit: .day),
                        y: .value("NZ$", day.total)
                    )
                    .foregroundStyle(by: .value("Category", day.category))
                }
                if averagePerDay > 0 {
                    RuleMark(y: .value("Average", averagePerDay))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
                        .foregroundStyle(Color.secondary)
                }
            }
            .chartForegroundStyleScale([Self.nightsSeries: Self.nightsColor, Self.vanSeries: Self.vanColor])
            .chartYAxis { AxisMarks(position: .leading) }
            .frame(height: 200)
        }
    }

    private func groupCard(title: LocalizedStringKey, color: Color, groups: [GroupTotal]) -> some View {
        Card(title: title) {
            Chart(groups) { group in
                BarMark(
                    x: .value("NZ$", group.total),
                    y: .value("Group", group.name)
                )
                .foregroundStyle(color.gradient)
                .annotation(position: .trailing) {
                    Text(Money.nzd(group.total)).font(.caption2).foregroundStyle(.secondary)
                }
            }
            .chartXAxis(.hidden)
            .frame(height: CGFloat(groups.count) * 34 + 10)

            VStack(spacing: 6) {
                ForEach(groups) { group in
                    HStack {
                        Text(group.name)
                        Spacer()
                        Text("\(group.countText) · avg \(Money.nzd(group.average))")
                            .foregroundStyle(.secondary)
                    }
                    .font(.footnote)
                }
            }
            .padding(.top, 4)
        }
    }
}

private struct StatTile: View {
    let title: LocalizedStringKey
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.title3.weight(.semibold)).monospacedDigit()
                .lineLimit(1).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

private struct Card<Content: View>: View {
    let title: LocalizedStringKey
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.headline)
            content
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}
