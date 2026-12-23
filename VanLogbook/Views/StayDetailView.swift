import SwiftUI
import MapKit

struct StayDetailView: View {
    let stay: Stay
    @State private var editing = false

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
        }
        .navigationTitle(stay.displayName)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Button("Edit") { editing = true }
        }
        .sheet(isPresented: $editing) { StayEditorView(stay: stay) }
    }
}
