import SwiftUI
import SwiftData

struct StayListView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Stay.date, order: .reverse) private var stays: [Stay]
    @State private var showingNew = false
    @State private var showingExport = false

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
                        }
                        .onDelete(perform: delete)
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
                    Button { showingExport = true } label: {
                        Label("Backup", systemImage: "externaldrive")
                    }
                }
            }
            .sheet(isPresented: $showingNew) { StayEditorView(stay: nil) }
            .sheet(isPresented: $showingExport) { ExportView(stays: stays) }
        }
    }

    private func delete(at offsets: IndexSet) {
        for index in offsets { context.delete(stays[index]) }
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
