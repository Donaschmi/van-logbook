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
                        ForEach(stays) { stay in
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
                    }
                }
            }
            .navigationTitle("Logbook")
            .toolbar {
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
