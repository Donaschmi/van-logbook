import SwiftUI
import SwiftData

/// The user's van, any make or model: fuel, services, repairs, running costs and reminders.
struct VanView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \VanEntry.date, order: .reverse) private var entries: [VanEntry]
    @AppStorage("serviceIntervalKm") private var serviceIntervalKm = 5000
    @AppStorage("serviceIntervalMonths") private var serviceIntervalMonths = 6
    @State private var newKind: VanEntryKind?
    @State private var editing: VanEntry?
    @State private var showSettings = false
    @State private var deleting: VanEntry?

    private var stats: VanStats { VanStats(entries) }

    var body: some View {
        NavigationStack {
            List {
                if entries.isEmpty {
                    ContentUnavailableView {
                        Label("No van costs yet", systemImage: "fuelpump")
                    } description: {
                        Text("Snap the pump screen or receipt after filling up, or log a service, WOF or RUC.")
                    } actions: {
                        Button("Scan a fuel receipt") { newKind = .fuel }
                            .buttonStyle(.borderedProminent)
                    }
                    .listRowBackground(Color.clear)
                } else {
                    Section { dashboard }
                    Section("Reminders") { reminderRows }
                    Section("History") {
                        ForEach(entries) { entry in
                            Button { editing = entry } label: { VanEntryRow(entry: entry) }
                                .foregroundStyle(.primary)
                                .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                    // Not the destructive role: it would take the row away before the answer.
                                    Button("Delete") { deleting = entry }.tint(.red)
                                }
                        }
                    }
                }
            }
            .navigationTitle("Van")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { showSettings = true } label: { Label("Service interval", systemImage: "gearshape") }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button { newKind = .fuel } label: { Label("Fuel", systemImage: VanEntryKind.fuel.symbol) }
                        Divider()
                        ForEach(VanEntryKind.allCases.filter { $0 != .fuel }) { kind in
                            Button { newKind = kind } label: { Label(kind.label, systemImage: kind.symbol) }
                        }
                    } label: {
                        Label("Add", systemImage: "plus")
                    }
                }
            }
            .alert("Delete this entry?", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }), presenting: deleting) { item in
                Button("Delete", role: .destructive) { delete(item) }
                Button("Cancel", role: .cancel) {}
            } message: { item in
                Text("\(item.displayTitle), \(item.date.formatted(.dateTime.day().month())). You can't undo this.")
            }
            .sheet(item: $newKind) { kind in VanEntryEditorView(entry: nil, kind: kind) }
            .sheet(item: $editing) { entry in VanEntryEditorView(entry: entry, kind: entry.kind) }
            .sheet(isPresented: $showSettings) { settings }
            .task(id: reminderKey) {
                #if DEBUG
                if Screenshots.isActive { return } // No permission prompt in the pictures.
                #endif
                await Reminders.refresh(wofExpiry: stats.wofExpiry,
                                        regoExpiry: stats.regoExpiry,
                                        selfContainedExpiry: stats.selfContainedExpiry,
                                        nextServiceDate: stats.nextServiceDate(months: serviceIntervalMonths),
                                        nextServiceKm: stats.nextServiceKm(interval: serviceIntervalKm),
                                        rucValidToKm: stats.rucValidToKm,
                                        readings: stats.odometerReadings)
            }
        }
    }

    private func perKm(_ value: Double) -> String {
        value.formatted(.currency(code: "NZD").precision(.fractionLength(2))) + "/km"
    }

    /// Changes whenever something the reminders depend on does.
    private var reminderKey: String {
        let dates = [stats.wofExpiry, stats.regoExpiry, stats.selfContainedExpiry,
                     stats.nextServiceDate(months: serviceIntervalMonths)].map { $0?.timeIntervalSince1970 ?? 0 }
        let km = [stats.nextServiceKm(interval: serviceIntervalKm), stats.rucValidToKm].map { $0 ?? 0 }
        let readings = stats.odometerReadings.map { "\($0.date.timeIntervalSince1970):\($0.km)" }
        return "\(dates)|\(km)|\(readings)"
    }

    private var dashboard: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], alignment: .leading, spacing: 14) {
            Metric(title: "Odometer", value: stats.currentOdometer.map { "\($0.formatted()) km" } ?? "–")
            Metric(title: "Fuel use", value: stats.litresPer100km.map { $0.formatted(.number.precision(.fractionLength(1))) + " L/100 km" } ?? "–")
            Metric(title: "Running cost", value: stats.costPerKm.map { perKm($0) } ?? "–")
            Metric(title: "Fuel cost", value: stats.fuelCostPerKm.map { perKm($0) } ?? "–")
            Metric(title: "Spent on the van", value: stats.total.formatted(.currency(code: "NZD")))
            Metric(title: "Of which fuel", value: stats.fuelTotal.formatted(.currency(code: "NZD")))
        }
        .padding(.vertical, 6)
    }

    @ViewBuilder
    private var reminderRows: some View {
        let odo = stats.currentOdometer
        if let next = stats.nextServiceKm(interval: serviceIntervalKm) {
            let left = odo.map { next - $0 }
            ReminderRow(symbol: "wrench.and.screwdriver.fill",
                        title: String(localized: "Service at \(next.formatted()) km"),
                        detail: left.map { $0 >= 0 ? String(localized: "\($0.formatted()) km to go") : String(localized: "Overdue by \((-$0).formatted()) km") },
                        urgent: (left ?? .max) < 500)
        }
        if let due = stats.nextServiceDate(months: serviceIntervalMonths) {
            ReminderRow(symbol: "calendar",
                        title: String(localized: "Service by \(due.formatted(date: .abbreviated, time: .omitted))"),
                        detail: due.formatted(.relative(presentation: .named)),
                        urgent: due.timeIntervalSinceNow < 14 * 86_400)
        }
        if let wof = stats.wofExpiry {
            ReminderRow(symbol: "checkmark.seal.fill",
                        title: String(localized: "WOF until \(wof.formatted(date: .abbreviated, time: .omitted))"),
                        detail: wof.formatted(.relative(presentation: .named)),
                        urgent: wof.timeIntervalSinceNow < 30 * 86_400)
        }
        if let rego = stats.regoExpiry {
            ReminderRow(symbol: "doc.text.fill",
                        title: String(localized: "Rego until \(rego.formatted(date: .abbreviated, time: .omitted))"),
                        detail: rego.formatted(.relative(presentation: .named)),
                        urgent: rego.timeIntervalSinceNow < 30 * 86_400)
        }
        if let warrant = stats.selfContainedExpiry {
            ReminderRow(symbol: "toilet.fill",
                        title: String(localized: "Green warrant until \(warrant.formatted(date: .abbreviated, time: .omitted))"),
                        detail: warrant.formatted(.relative(presentation: .named)),
                        urgent: warrant.timeIntervalSinceNow < 30 * 86_400)
        }
        if let ruc = stats.rucValidToKm {
            let left = odo.map { ruc - $0 }
            ReminderRow(symbol: "road.lanes",
                        title: String(localized: "RUC paid to \(ruc.formatted()) km"),
                        detail: left.map { $0 >= 0 ? String(localized: "\($0.formatted()) km left") : String(localized: "Expired \((-$0).formatted()) km ago") },
                        urgent: (left ?? .max) < 500)
        }
        if stats.lastService == nil && stats.wofExpiry == nil && stats.regoExpiry == nil
            && stats.selfContainedExpiry == nil && stats.rucValidToKm == nil {
            Text("Log a service, WOF, rego, green warrant or RUC licence and the next due dates show up here.")
                .font(.footnote).foregroundStyle(.secondary)
        }
    }

    private var settings: some View {
        NavigationStack {
            Form {
                Section {
                    Stepper("Every \(serviceIntervalKm.formatted()) km", value: $serviceIntervalKm, in: 1000...30000, step: 500)
                    Stepper("Or every \(serviceIntervalMonths) months", value: $serviceIntervalMonths, in: 1...24)
                } header: {
                    Text("Service interval")
                } footer: {
                    Text("Counted from the last service you logged. The right interval depends on your van: check its handbook or ask your mechanic.")
                }
            }
            .navigationTitle("Reminders")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { showSettings = false } } }
        }
        .presentationDetents([.medium])
    }

    private func delete(_ entry: VanEntry) {
        context.delete(entry)
        try? context.save()
    }
}

private struct Metric: View {
    let title: LocalizedStringKey
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.headline).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
        }
    }
}

private struct ReminderRow: View {
    let symbol: String
    let title: String
    let detail: String?
    let urgent: Bool

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .foregroundStyle(urgent ? .red : .accentColor)
                .frame(width: 24)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                if let detail {
                    Text(detail).font(.caption).foregroundStyle(urgent ? .red : .secondary)
                }
            }
        }
    }
}

struct VanEntryRow: View {
    let entry: VanEntry

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: entry.kind.symbol)
                .foregroundStyle(.white)
                .frame(width: 34, height: 34)
                .background(entry.kind.color, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.displayTitle).font(.body).lineLimit(1)
                Text(subtitle).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer()
            Text(entry.cost.formatted(.currency(code: "NZD")))
                .font(.subheadline.monospacedDigit())
        }
    }

    private var subtitle: String {
        var parts = [entry.date.formatted(.dateTime.day().month())]
        if entry.kind == .fuel, let p = entry.pricePerLitre { parts.append(String(format: "$%.3f/L", p)) }
        if let odo = entry.odometer { parts.append("\(odo.formatted()) km") }
        if !entry.placeName.isEmpty { parts.append(entry.placeName) }
        return parts.joined(separator: " · ")
    }
}
