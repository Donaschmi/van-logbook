import SwiftUI
import MapKit

struct StayDetailView: View {
    let stay: Stay
    @State private var editing = false
    @State private var copied: String?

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

            Section {
                copyButton("Copy the text", systemImage: "doc.on.doc", value: journalText)
                if stay.hasLocation {
                    copyButton("Copy the coordinates", systemImage: "mappin.and.ellipse", value: coordinatesText)
                }
            } footer: {
                Text("To paste into PolarSteps, a blog or a message.")
            }
        }
        .navigationTitle(stay.displayName)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Button("Edit") { editing = true }
        }
        .sheet(isPresented: $editing) { StayEditorView(stay: stay) }
    }

    private var coordinatesText: String { String(format: "%.5f, %.5f", stay.latitude, stay.longitude) }

    // Both open with the spot as the destination. Without the Google Maps app, its
    // address opens in the browser.
    private var appleMaps: URL? {
        URL(string: String(format: "https://maps.apple.com/?daddr=%.5f,%.5f&dirflg=d", stay.latitude, stay.longitude))
    }

    private var googleMaps: URL? {
        URL(string: String(format: "https://www.google.com/maps/dir/?api=1&destination=%.5f,%.5f&travelmode=driving", stay.latitude, stay.longitude))
    }

    private var journalText: String {
        let place = [stay.displayName, stay.region].filter { !$0.isEmpty }.joined(separator: ", ")
        return [place, stay.date.formatted(date: .long, time: .omitted), stay.notes]
            .filter { !$0.isEmpty }.joined(separator: "\n")
    }

    private func copyButton(_ title: LocalizedStringKey, systemImage: String, value: String) -> some View {
        Button {
            UIPasteboard.general.string = value
            copied = value
        } label: {
            Label(copied == value ? "Copied" : title, systemImage: copied == value ? "checkmark" : systemImage)
        }
    }
}
