import SwiftUI
import MapKit

/// Tap the map to place the spot, for nights logged after the fact.
struct LocationPickerView: View {
    let onPick: (CLLocationCoordinate2D) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var picked: CLLocationCoordinate2D?
    @State private var position: MapCameraPosition

    init(initial: CLLocationCoordinate2D?, onPick: @escaping (CLLocationCoordinate2D) -> Void) {
        self.onPick = onPick
        _picked = State(initialValue: initial)
        if let initial {
            _position = State(initialValue: .region(MKCoordinateRegion(
                center: initial,
                span: MKCoordinateSpan(latitudeDelta: 0.05, longitudeDelta: 0.05)
            )))
        } else {
            _position = State(initialValue: .region(NZRegions.overview))
        }
    }

    var body: some View {
        NavigationStack {
            MapReader { proxy in
                Map(position: $position) {
                    if let picked {
                        Marker("Spot", coordinate: picked)
                    }
                    UserAnnotation()
                }
                .onTapGesture { point in
                    if let coordinate = proxy.convert(point, from: .local) {
                        picked = coordinate
                    }
                }
                .mapControls {
                    MapUserLocationButton()
                    MapCompass()
                }
            }
            .safeAreaInset(edge: .bottom) {
                Text("Tap the map to place the pin")
                    .font(.footnote)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(.thinMaterial, in: Capsule())
                    .padding(.bottom, 8)
            }
            .navigationTitle("Pick spot")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Use") {
                        if let picked { onPick(picked) }
                        dismiss()
                    }
                    .disabled(picked == nil)
                }
            }
        }
    }
}
