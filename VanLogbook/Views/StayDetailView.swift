import SwiftUI
import MapKit

struct StayDetailView: View {
    let stay: Stay
    @State private var editing = false
    @State private var copied = false

    var body: some View {
        List {
            if let data = stay.photoData, let image = UIImage(data: data) {
                Section {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .listRowInsets(EdgeInsets())
                }
            }

            if stay.hasLocation {
                Section {
                    Map(initialPosition: .region(MKCoordinateRegion(
                        center: stay.coordinate,
                        span: MKCoordinateSpan(latitudeDelta: 0.03, longitudeDelta: 0.03)
                    ))) {
                        Marker(stay.displayName, systemImage: stay.campType.symbol, coordinate: stay.coordinate)
                            .tint(stay.campType.color)
                    }
                    .id("\(stay.latitude),\(stay.longitude)")
                    .frame(height: 180)
                    .listRowInsets(EdgeInsets())
                    Menu {
                        if let appleMaps { Link("Apple Maps", destination: appleMaps) }
                        if let googleMaps { Link("Google Maps", destination: googleMaps) }
                    } label: {
                        Label("Directions", systemImage: "arrow.triangle.turn.up.right.diamond.fill")
                    }
                }
            }

            Section {
                ShareLink(item: shareText) {
                    Label("Share", systemImage: "square.and.arrow.up")
                }
                Button {
                    UIPasteboard.general.string = shareText
                    copied = true
                } label: {
                    Label(copied ? "Copied" : "Copy", systemImage: copied ? "checkmark" : "doc.on.doc")
                }
            } footer: {
                Text("The place, date, notes and position, for a friend, PolarSteps or a blog.")
            }

            Section {
                LabeledContent("Night of", value: stay.date.formatted(date: .complete, time: .omitted))
                LabeledContent("Region", value: stay.region.isEmpty ? String(localized: "Not set") : stay.region)
                LabeledContent("Type", value: stay.campType.label)
                LabeledContent("Cost", value: Money.nzd(stay.cost))
                if stay.rating > 0 {
                    LabeledContent("Rating") {
                        Text(String(repeating: "★", count: stay.rating)).foregroundStyle(.yellow)
                    }
                }
                if stay.hasLocation {
                    LabeledContent("GPS", value: String(format: "%.5f, %.5f", stay.latitude, stay.longitude))
                        .textSelection(.enabled)
                }
            }

            let facilities = Facility.allCases.filter { stay.facilities.contains($0) }
            if !facilities.isEmpty {
                Section("Facilities") {
                    ForEach(facilities) { facility in
                        Label(facility.label, systemImage: facility.symbol)
                    }
                }
            }

            if !stay.notes.isEmpty {
                Section("Notes") { Text(stay.notes) }
            }
        }
        .navigationTitle(stay.displayName)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Button("Edit") { editing = true }
        }
        .onChange(of: shareText) { _, _ in copied = false }
        .sheet(isPresented: $editing) { StayEditorView(stay: stay) }
    }

    // Both open with the spot as the destination. Without the Google Maps app, its
    // address opens in the browser.
    private var appleMaps: URL? {
        URL(string: String(format: "https://maps.apple.com/?daddr=%.5f,%.5f&dirflg=d", stay.latitude, stay.longitude))
    }

    private var googleMaps: URL? {
        URL(string: String(format: "https://www.google.com/maps/dir/?api=1&destination=%.5f,%.5f&travelmode=driving", stay.latitude, stay.longitude))
    }

    /// Ends with a Google Maps link, as it also opens on a friend's Android phone.
    private var shareText: String {
        let place = [stay.displayName, stay.region].filter { !$0.isEmpty }.joined(separator: ", ")
        var lines = [place, stay.date.formatted(date: .long, time: .omitted), stay.notes]
        if stay.hasLocation {
            let position = String(format: "%.5f,%.5f", stay.latitude, stay.longitude)
            lines += [position, "https://www.google.com/maps/search/?api=1&query=\(position)"]
        }
        return lines.filter { !$0.isEmpty }.joined(separator: "\n")
    }
}
