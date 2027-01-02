import SwiftUI
import SwiftData
import MapKit

struct StaysMapView: View {
    @Query(sort: \Stay.date) private var stays: [Stay]
    @Query(sort: \VanEntry.date) private var vanEntries: [VanEntry]
    @State private var position: MapCameraPosition = .automatic
    @State private var selected: Stay?
    @State private var selectedVanEntry: VanEntry?
    @State private var showingSummary = false
    @AppStorage("showRoute") private var showRoute = true
    /// Pin kinds the user switched off, e.g. "stay.doc,van.fuel".
    @AppStorage("hiddenPinKinds") private var hiddenRaw = ""

    private var hidden: Set<String> { Set(hiddenRaw.split(separator: ",").map(String.init)) }

    private var located: [Stay] { stays.filter(\.hasLocation) }
    private var visibleStays: [Stay] { located.filter { !hidden.contains(Self.key($0.campType)) } }
    private var visibleVanEntries: [VanEntry] {
        vanEntries.filter { $0.hasLocation && !hidden.contains(Self.key($0.kind)) }
    }
    private var filtering: Bool { !hidden.isEmpty }

    static func key(_ type: CampType) -> String { "stay.\(type.rawValue)" }
    static func key(_ kind: VanEntryKind) -> String { "van.\(kind.rawValue)" }

    var body: some View {
        NavigationStack {
            Map(position: $position) {
                if showRoute && located.count > 1 {
                    MapPolyline(coordinates: located.map(\.coordinate))
                        .stroke(Color.accentColor.opacity(0.6), lineWidth: 3)
                }
                ForEach(visibleStays) { stay in
                    Annotation(stay.displayName, coordinate: stay.coordinate) {
                        StayPin(stay: stay)
                            .onTapGesture { selected = stay }
                    }
                }
                ForEach(visibleVanEntries) { entry in
                    Annotation(entry.placeName, coordinate: CLLocationCoordinate2D(latitude: entry.latitude, longitude: entry.longitude)) {
                        VanPin(kind: entry.kind)
                            .onTapGesture { selectedVanEntry = entry }
                    }
                }
                UserAnnotation()
            }
            .mapControls {
                MapUserLocationButton()
                MapCompass()
                MapScaleView()
            }
            .overlay(alignment: .top) {
                if located.isEmpty {
                    Text("Nights you log will appear here")
                        .font(.footnote)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(.thinMaterial, in: Capsule())
                        .padding(.top, 8)
                }
            }
            .navigationTitle("Map")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Text(Counted.nights(visibleStays.count)).font(.subheadline).foregroundStyle(.secondary).fixedSize()
                }
                if !located.isEmpty {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button { showingSummary = true } label: { Label("Trip summary", systemImage: "square.and.arrow.up") }
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Section("Nights") {
                            ForEach(CampType.allCases) { type in
                                Toggle(isOn: visibility(Self.key(type))) {
                                    Label(type.label, systemImage: type.symbol)
                                }
                            }
                        }
                        Section("Van") {
                            ForEach(VanEntryKind.allCases) { kind in
                                Toggle(isOn: visibility(Self.key(kind))) {
                                    Label(kind.label, systemImage: kind.symbol)
                                }
                            }
                        }
                        Section {
                            Toggle("Show route", isOn: $showRoute)
                            if filtering {
                                Button("Show all pins") { hiddenRaw = "" }
                            }
                            Button("Fit everything") { withAnimation { position = .automatic } }
                        }
                    } label: {
                        Label("Filter pins",
                              systemImage: filtering ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
                    }
                    // Keep the menu open while ticking several boxes.
                    .menuActionDismissBehavior(.disabled)
                }
            }
            .sheet(isPresented: $showingSummary) { TripSummaryView() }
            .sheet(item: $selectedVanEntry) { entry in
                VanEntryEditorView(entry: entry, kind: entry.kind)
            }
            .sheet(item: $selected) { stay in
                NavigationStack { StayDetailView(stay: stay) }
                    .presentationDetents([.medium, .large])
            }
        }
    }

    private func visibility(_ key: String) -> Binding<Bool> {
        Binding(
            get: { !hidden.contains(key) },
            set: { show in
                var set = hidden
                if show { set.remove(key) } else { set.insert(key) }
                hiddenRaw = set.sorted().joined(separator: ",")
            }
        )
    }
}

struct StayPin: View {
    let stay: Stay

    var body: some View {
        Image(systemName: stay.campType.symbol)
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: 28, height: 28)
            .background(stay.campType.color, in: Circle())
            .overlay(Circle().stroke(.white, lineWidth: 2))
            .shadow(radius: 2, y: 1)
    }
}

/// Smaller rounded-square marker in the entry's colour, so van costs
/// (fuel stops, garages…) read differently from nights.
struct VanPin: View {
    let kind: VanEntryKind

    var body: some View {
        Image(systemName: kind.symbol)
            .font(.system(size: 10, weight: .bold))
            .foregroundStyle(.white)
            .frame(width: 22, height: 22)
            .background(kind.color, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).stroke(.white, lineWidth: 1.5))
            .shadow(radius: 1.5, y: 1)
    }
}
