import SwiftUI
import SwiftData
import Charts

struct SpendView: View {
    @Query(sort: \Stay.date) private var stays: [Stay]
    @State private var range: SpendRange = .all

    enum SpendRange: String, CaseIterable, Identifiable {
        case week = "7 days", month = "30 days", all = "All"
        var id: String { rawValue }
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
        let total: Double
        var id: Date { day }
    }

    struct GroupTotal: Identifiable {
        let name: String
        let total: Double
        let nights: Int
        var id: String { name }
        var average: Double { nights == 0 ? 0 : total / Double(nights) }
    }

    private var filtered: [Stay] {
        guard let days = range.days else { return stays }
        let calendar = Calendar.current
        let cutoff = calendar.date(byAdding: .day, value: -(days - 1), to: calendar.startOfDay(for: .now)) ?? .distantPast
        return stays.filter { $0.date >= cutoff }
    }

    private var total: Double { filtered.reduce(0) { $0 + $1.cost } }
    private var averagePerNight: Double { filtered.isEmpty ? 0 : total / Double(filtered.count) }
    private var freeNights: Int { filtered.filter { $0.cost == 0 }.count }

    private var dayTotals: [DayTotal] {
        Dictionary(grouping: filtered, by: \.day)
            .map { DayTotal(day: $0.key, total: $0.value.reduce(0) { $0 + $1.cost }) }
            .sorted { $0.day < $1.day }
    }

    private func totals(by key: (Stay) -> String) -> [GroupTotal] {
        Dictionary(grouping: filtered, by: key)
            .map { GroupTotal(name: $0.key, total: $0.value.reduce(0) { $0 + $1.cost }, nights: $0.value.count) }
            .sorted { $0.total == $1.total ? $0.name < $1.name : $0.total > $1.total }
    }

    var body: some View {
        NavigationStack {
            Group {
                if stays.isEmpty {
                    ContentUnavailableView("No spending yet",
                                           systemImage: "chart.bar",
                                           description: Text("Costs from the nights you log show up here."))
                } else {
                    ScrollView {
                        VStack(spacing: 16) {
                            Picker("Range", selection: $range) {
                                ForEach(SpendRange.allCases) { Text($0.rawValue).tag($0) }
                            }
                            .pickerStyle(.segmented)

                            summary
                            if filtered.isEmpty {
                                Text("No nights in this range.").foregroundStyle(.secondary).padding()
                            } else {
                                dailyCard
                                groupCard(title: "By region", groups: totals { $0.regionOrUnknown })
                                groupCard(title: "By type of spot", groups: totals { $0.campType.label })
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
            StatTile(title: "Total", value: total.formatted(.currency(code: "NZD")))
            StatTile(title: "Per night", value: averagePerNight.formatted(.currency(code: "NZD")))
            StatTile(title: "Nights", value: "\(filtered.count)")
            StatTile(title: "Free nights", value: "\(freeNights)")
        }
    }

    private var dailyCard: some View {
        Card(title: "Per day") {
            Chart {
                ForEach(dayTotals) { day in
                    BarMark(
                        x: .value("Day", day.day, unit: .day),
                        y: .value("NZ$", day.total)
                    )
                    .foregroundStyle(Color.accentColor)
                }
                if averagePerNight > 0 {
                    RuleMark(y: .value("Average", averagePerNight))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
                        .foregroundStyle(.secondary)
                        .annotation(position: .top, alignment: .leading) {
                            Text("avg \(averagePerNight.formatted(.currency(code: "NZD")))")
                                .font(.caption2).foregroundStyle(.secondary)
                        }
                }
            }
            .chartYAxis { AxisMarks(position: .leading) }
            .frame(height: 200)
        }
    }

    private func groupCard(title: String, groups: [GroupTotal]) -> some View {
        Card(title: title) {
            Chart(groups) { group in
                BarMark(
                    x: .value("NZ$", group.total),
                    y: .value("Group", group.name)
                )
                .foregroundStyle(Color.accentColor.gradient)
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
                        Text("\(group.nights) night\(group.nights == 1 ? "" : "s") · avg \(Money.nzd(group.average))")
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
    let title: String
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
    let title: String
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
