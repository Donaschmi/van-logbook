import SwiftUI
import SwiftData
import MapKit

struct StaysMapView: View {
    @Query(sort: \Stay.date) private var stays: [Stay]
    @State private var position: MapCameraPosition = .automatic
    @State private var selected: Stay?
    @AppStorage("showRoute") private var showRoute = true

    private var located: [Stay] { stays.filter(\.hasLocation) }

    var body: some View {
        NavigationStack {
            Map(position: $position) {
                if showRoute && located.count > 1 {
                    MapPolyline(coordinates: located.map(\.coordinate))
                        .stroke(Color.accentColor.opacity(0.6), lineWidth: 3)
                }
                ForEach(located) { stay in
                    Annotation(stay.displayName, coordinate: stay.coordinate) {
                        StayPin(stay: stay)
                            .onTapGesture { selected = stay }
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
                    Text("\(located.count) nights").font(.subheadline).foregroundStyle(.secondary)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Toggle("Show route", isOn: $showRoute)
                        Button("Fit all nights") { withAnimation { position = .automatic } }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
            }
            .sheet(item: $selected) { stay in
                NavigationStack { StayDetailView(stay: stay) }
                    .presentationDetents([.medium, .large])
            }
        }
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
