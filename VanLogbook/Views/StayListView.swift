import SwiftUI
import SwiftData

struct StayListView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Stay.date, order: .reverse) private var stays: [Stay]
    @State private var showingNew = false
    @State private var showingExport = false
    @State private var showingReminder = false
    @State private var showingAbout = false
    @State private var showingTutorial = false
    @State private var deleting: Stay?
    /// Two screens can't be shown at once, so Backup opens when the tutorial has closed.
    @State private var backupAfterTutorial = false

    @State private var search = ""
    @State private var types: Set<CampType> = []
    @State private var onlyFree = false
    @State private var onlyBest = false

    private struct Month: Identifiable {
        let start: Date
        let stays: [Stay]
        var id: Date { start }
    }

    private var hasFilter: Bool { !types.isEmpty || onlyFree || onlyBest }
    private var searchText: String { search.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var filtering: Bool { hasFilter || !searchText.isEmpty }
    private var tonightLogged: Bool { stays.contains { Calendar.current.isDateInToday($0.date) } }

    private var visible: [Stay] {
        stays.filter { stay in
            (types.isEmpty || types.contains(stay.campType))
                && (!onlyFree || stay.cost == 0)
                && (!onlyBest || stay.rating >= 4)
                && (searchText.isEmpty || [stay.placeName, stay.region, stay.notes].contains { $0.localizedStandardContains(searchText) })
        }
    }

    private var months: [Month] {
        Dictionary(grouping: visible) { Calendar.current.dateInterval(of: .month, for: $0.date)?.start ?? $0.day }
            .map { Month(start: $0.key, stays: $0.value) }
            .sorted { $0.start > $1.start }
    }

    private var filterMenu: some View {
        Menu {
            Section("Type") {
                ForEach(CampType.allCases) { type in
                    Toggle(isOn: Binding(get: { types.contains(type) },
                                         set: { if $0 { types.insert(type) } else { types.remove(type) } })) {
                        Label(type.label, systemImage: type.symbol)
                    }
                }
            }
            Section {
                Toggle(isOn: $onlyFree) { Label("Free nights", systemImage: "gift") }
                Toggle(isOn: $onlyBest) { Label("4 stars or more", systemImage: "star") }
            }
            if hasFilter {
                Button("Show all nights") {
                    types = []
                    onlyFree = false
                    onlyBest = false
                }
            }
        } label: {
            Label("Filter nights", systemImage: hasFilter ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
        }
        // Keep the menu open while ticking several boxes.
        .menuActionDismissBehavior(.disabled)
    }

    var body: some View {
        NavigationStack {
            Group {
                if stays.isEmpty {
                    ContentUnavailableView {
                        Label("No nights logged yet", systemImage: "moon.stars")
                    } description: {
                        Text("Log where you're sleeping tonight. GPS works without signal.")
                    } actions: {
                        Button("Log tonight") { showingNew = true }
                            .buttonStyle(.borderedProminent)
                        Button("Restore from backup") { showingExport = true }
                    }
                } else {
                    List {
                        if !filtering && !tonightLogged {
                            Button { showingNew = true } label: {
                                Label("Log tonight", systemImage: "moon.stars.fill").font(.headline)
                            }
                        }
                        ForEach(months) { month in
                            Section {
                                ForEach(month.stays) { stay in
                                    NavigationLink {
                                        StayDetailView(stay: stay)
                                    } label: {
                                        StayRow(stay: stay)
                                    }
                                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                        // Not the destructive role: it would take the row away before the answer.
                                        Button("Delete") { deleting = stay }.tint(.red)
                                    }
                                }
                            } header: {
                                HStack {
                                    Text(month.start.formatted(.dateTime.month(.wide).year()))
                                    Spacer()
                                    Text("\(Counted.nights(month.stays.count)) · \(Money.nzd(month.stays.reduce(0) { $0 + $1.cost }))")
                                }
                            }
                        }
                    }
                    .overlay {
                        if filtering && visible.isEmpty {
                            ContentUnavailableView("No matching nights", systemImage: "magnifyingglass",
                                                   description: Text("Try another word, or change the filter."))
                        }
                    }
                    .searchable(text: $search, prompt: "Place, region or notes")
                }
            }
            .navigationTitle("Logbook")
            .toolbar {
                if !stays.isEmpty {
                    ToolbarItem(placement: .topBarTrailing) { filterMenu }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showingNew = true } label: {
                        Label("Log a night", systemImage: "plus")
                    }
                }
                ToolbarItem(placement: .topBarLeading) {
                    Menu {
                        Button { showingExport = true } label: {
                            Label("Backup & restore", systemImage: "externaldrive")
                        }
                        Button { showingReminder = true } label: {
                            Label("Evening reminder", systemImage: "bell")
                        }
                        Button { showingTutorial = true } label: {
                            Label("Show the tutorial", systemImage: "questionmark.circle")
                        }
                        Button { showingAbout = true } label: {
                            Label("About & privacy", systemImage: "info.circle")
                        }
                    } label: {
                        Label("Settings", systemImage: "gearshape")
                    }
                }
            }
            .alert("Delete this night?", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }), presenting: deleting) { item in
                Button("Delete", role: .destructive) { delete(item) }
                Button("Cancel", role: .cancel) {}
            } message: { item in
                Text("\(item.displayName), \(item.date.formatted(.dateTime.day().month())). You can't undo this.")
            }
            .sheet(isPresented: $showingNew) { StayEditorView(stay: nil) }
            .sheet(isPresented: $showingExport) { ExportView(stays: stays) }
            .sheet(isPresented: $showingReminder) { EveningReminderView() }
            .sheet(isPresented: $showingAbout) { AboutView() }
            .fullScreenCover(isPresented: $showingTutorial, onDismiss: openBackupIfAsked) {
                TutorialView { backupAfterTutorial = true }
            }
            .onAppear(perform: showTutorialOnFirstLaunch)
        }
    }

    private func showTutorialOnFirstLaunch() {
        guard Tutorial.shouldShow(in: context) else { return }
        // No slide-up: on first launch the tutorial is simply the first screen.
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) { showingTutorial = true }
    }

    private func openBackupIfAsked() {
        guard backupAfterTutorial else { return }
        backupAfterTutorial = false
        showingExport = true
    }

    private func delete(_ stay: Stay) {
        context.delete(stay)
        try? context.save()
    }
}

struct StayRow: View {
    let stay: Stay

    var body: some View {
        HStack(spacing: 12) {
            StayThumbnail(stay: stay, size: 56)
            VStack(alignment: .leading, spacing: 2) {
                Text(stay.displayName).font(.headline).lineLimit(1)
                Text(stay.date.formatted(.dateTime.weekday(.abbreviated).day().month()))
                    .font(.subheadline).foregroundStyle(.secondary)
                if !stay.region.isEmpty {
                    Text(stay.region).font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer()
            Text(Money.nzd(stay.cost))
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(stay.cost == 0 ? .green : .primary)
        }
        .padding(.vertical, 2)
    }
}

struct StayThumbnail: View {
    let stay: Stay
    let size: CGFloat

    var body: some View {
        Group {
            if let data = stay.photoData, let image = UIImage(data: data) {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                ZStack {
                    stay.campType.color.opacity(0.15)
                    Image(systemName: stay.campType.symbol).foregroundStyle(stay.campType.color)
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

extension CampType {
    var color: Color {
        switch self {
        case .freedom: .indigo
        case .doc: .green
        case .holidayPark: .orange
        case .privateLand: .brown
        case .other: .gray
        }
    }
}
