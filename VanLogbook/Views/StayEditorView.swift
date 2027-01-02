import SwiftUI
import SwiftData
import PhotosUI
import CoreLocation

/// Create a new night (stay == nil) or edit an existing one.
struct StayEditorView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    let stay: Stay?

    @State private var date = Date.now
    @State private var coordinate: CLLocationCoordinate2D?
    @State private var placeName = ""
    @State private var region = ""
    @State private var campType = CampType.freedom
    /// Nil while the field is empty, which counts as free.
    @State private var cost: Double?
    @FocusState private var costFocused: Bool
    @State private var facilities: Set<Facility> = []
    @State private var rating = 0
    @State private var notes = ""
    @State private var photoData: Data?
    @State private var nights = 1
    @State private var photoCoordinate: CLLocationCoordinate2D?
    /// Bumped whenever the spot is set by hand (photo or map), so a slow GPS fix that lands afterwards doesn't overwrite it.
    @State private var manualLocationVersion = 0

    @State private var photoItem: PhotosPickerItem?
    @State private var showCamera = false
    @State private var showMapPicker = false
    @State private var locating = false
    @State private var locationMessage: String?
    @State private var didLoad = false
    @StateObject private var locator = LocationFetcher()

    private var regionOptions: [String] {
        var names = NZRegions.names
        if !region.isEmpty && !names.contains(region) { names.append(region) }
        return names
    }

    var body: some View {
        NavigationStack {
            Form {
                // What only you know comes first; the spot and the date are usually filled in already.
                Section {
                    Picker("Type", selection: $campType) {
                        ForEach(CampType.allCases) { type in
                            Label(type.label, systemImage: type.symbol).tag(type)
                        }
                    }
                    HStack {
                        Text(nights > 1 ? String(localized: "Cost per night") : String(localized: "Cost"))
                        Spacer()
                        Text("NZ$").foregroundStyle(.secondary)
                        TextField("0", value: $cost, format: DecimalInput())
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .focused($costFocused)
                            .frame(minWidth: 20)
                            .fixedSize(horizontal: true, vertical: false)
                    }
                    // The field is only as wide as its number, so the whole row opens it.
                    .contentShape(Rectangle())
                    .onTapGesture { costFocused = true }
                } footer: {
                    if let cost, nights > 1, cost > 0 {
                        Text("\((cost * Double(nights)).formatted(.currency(code: "NZD"))) in total.")
                    } else {
                        Text("Leave at 0 for a free night.")
                    }
                }

                Section {
                    DatePicker(nights > 1 ? String(localized: "First night") : String(localized: "Night of"), selection: $date, displayedComponents: .date)
                    if stay == nil {
                        Stepper(value: $nights, in: 1...60) {
                            LabeledContent("Nights here", value: "\(nights)")
                        }
                    }
                } footer: {
                    if nights > 1, let last = Calendar.current.date(byAdding: .day, value: nights - 1, to: date) {
                        Text("Logs \(nights) nights, \(date.formatted(.dateTime.day().month())) to \(last.formatted(.dateTime.day().month())), at this spot.")
                    }
                }

                Section {
                    if let coordinate {
                        LabeledContent("GPS", value: String(format: "%.5f, %.5f", coordinate.latitude, coordinate.longitude))
                    }
                    Button {
                        Task { await fetchLocation() }
                    } label: {
                        HStack {
                            Label("Use current location", systemImage: "location.fill")
                            Spacer()
                            if locating { ProgressView() }
                        }
                    }
                    .disabled(locating)
                    if let photoCoordinate, !isSame(photoCoordinate, coordinate) {
                        Button {
                            usePhotoLocation(photoCoordinate)
                        } label: {
                            Label("Use photo's location", systemImage: "photo.badge.checkmark")
                        }
                    }
                    Button {
                        showMapPicker = true
                    } label: {
                        Label("Pick on map", systemImage: "mappin.and.ellipse")
                    }
                } header: {
                    Text("Where")
                } footer: {
                    if let locationMessage { Text(locationMessage) }
                }

                Section("Spot") {
                    TextField("Place name", text: $placeName)
                    Picker("Region", selection: $region) {
                        Text("Not set").tag("")
                        ForEach(regionOptions, id: \.self) { Text($0).tag($0) }
                    }
                }

                Section("Facilities") {
                    FacilityGrid(selection: $facilities)
                        .padding(.vertical, 4)
                }

                Section("Rating") {
                    RatingPicker(rating: $rating)
                }

                Section("Photo") {
                    if let photoData, let image = UIImage(data: photoData) {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFit()
                            .frame(maxHeight: 240)
                            .frame(maxWidth: .infinity)
                    }
                    PhotosPicker(selection: $photoItem, matching: .images) {
                        Label(photoData == nil ? String(localized: "Choose from library") : String(localized: "Replace from library"),
                              systemImage: "photo.on.rectangle")
                    }
                    if UIImagePickerController.isSourceTypeAvailable(.camera) {
                        Button {
                            showCamera = true
                        } label: {
                            Label("Take photo", systemImage: "camera")
                        }
                    }
                    if photoData != nil {
                        Button("Remove photo", role: .destructive) { photoData = nil }
                    }
                }

                Section("Notes") {
                    TextField("How was it? Noise, view, sandflies…", text: $notes, axis: .vertical)
                        .lineLimit(3...8)
                }
            }
            .navigationTitle(stay != nil ? String(localized: "Edit night") : nights > 1 ? String(localized: "New stay") : String(localized: "New night"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                }
            }
            .keyboardDoneButton()
            .onAppear(perform: load)
            .onChange(of: photoItem) { _, item in
                guard let item else { return }
                Task { await loadPhoto(item) }
            }
            .fullScreenCover(isPresented: $showCamera) {
                CameraPicker { image in
                    photoData = ImageTools.downscaledJPEG(image)
                }
                .ignoresSafeArea()
            }
            .sheet(isPresented: $showMapPicker) {
                LocationPickerView(initial: coordinate) { picked in
                    coordinate = picked
                    manualLocationVersion += 1
                    locationMessage = String(localized: "Placed on the map.")
                    Task {
                        await applyRegion(for: CLLocation(latitude: picked.latitude, longitude: picked.longitude))
                    }
                }
            }
        }
    }

    private func load() {
        guard !didLoad else { return }
        didLoad = true
        if let stay {
            date = stay.date
            coordinate = stay.hasLocation ? stay.coordinate : nil
            placeName = stay.placeName
            region = stay.region
            campType = stay.campType
            cost = stay.cost == 0 ? nil : stay.cost
            facilities = stay.facilities
            rating = stay.rating
            notes = stay.notes
            photoData = stay.photoData
        } else {
            Task { await fetchLocation() }
        }
    }

    private func fetchLocation() async {
        locating = true
        locationMessage = String(localized: "Getting a GPS fix… this can take a minute with no signal.")
        defer { locating = false }
        do {
            let versionAtStart = manualLocationVersion
            let location = try await locator.currentLocation()
            guard manualLocationVersion == versionAtStart else { return }
            coordinate = location.coordinate
            locationMessage = String(localized: "Accurate to about \(Int(location.horizontalAccuracy.rounded())) m.")
            await applyRegion(for: location)
        } catch is CancellationError {
            // A newer request replaced this one.
        } catch {
            locationMessage = String(localized: "Couldn't get your location (\(error.localizedDescription)). You can pick it on the map instead.")
        }
    }

    private func applyRegion(for location: CLLocation) async {
        let result = await RegionResolver.resolve(location)
        region = result.region
        if placeName.isEmpty, let name = result.placeName { placeName = name }
        if !result.fromGeocoder {
            locationMessage = (locationMessage.map { $0 + " " } ?? "") + String(localized: "Region guessed offline, check it's right.")
        }
    }

    private func loadPhoto(_ item: PhotosPickerItem) async {
        defer { photoItem = nil }
        guard let data = try? await item.loadTransferable(type: Data.self) else { return }
        let metadata = PhotoMetadata(data: data)
        photoData = ImageTools.downscaledJPEG(data)
        photoCoordinate = metadata.coordinate

        // For a new entry the photo is usually the best clue: take its place and date.
        guard stay == nil else { return }
        if let photoDate = metadata.date {
            date = photoDate
        }
        if let photoCoordinate = metadata.coordinate {
            usePhotoLocation(photoCoordinate)
        }
    }

    private func usePhotoLocation(_ c: CLLocationCoordinate2D) {
        coordinate = c
        manualLocationVersion += 1
        locationMessage = String(localized: "Location taken from the photo.")
        Task { await applyRegion(for: CLLocation(latitude: c.latitude, longitude: c.longitude)) }
    }

    private func isSame(_ a: CLLocationCoordinate2D, _ b: CLLocationCoordinate2D?) -> Bool {
        guard let b else { return false }
        return abs(a.latitude - b.latitude) < 0.00001 && abs(a.longitude - b.longitude) < 0.00001
    }

    private func save() {
        if stay == nil && nights > 1 {
            for offset in 0..<nights {
                let night = Stay()
                apply(to: night)
                night.date = Calendar.current.date(byAdding: .day, value: offset, to: date) ?? date
                context.insert(night)
            }
        } else {
            let target = stay ?? Stay()
            apply(to: target)
            if stay == nil { context.insert(target) }
        }
        try? context.save()
        dismiss()
    }

    private func apply(to target: Stay) {
        target.date = date
        target.latitude = coordinate?.latitude ?? 0
        target.longitude = coordinate?.longitude ?? 0
        target.placeName = placeName.trimmingCharacters(in: .whitespacesAndNewlines)
        target.region = region
        target.campType = campType
        target.cost = max(0, cost ?? 0)
        target.facilities = facilities
        target.rating = rating
        target.notes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        target.photoData = photoData
    }
}

struct FacilityGrid: View {
    @Binding var selection: Set<Facility>
    private let columns = [GridItem(.adaptive(minimum: 140), spacing: 8)]

    var body: some View {
        LazyVGrid(columns: columns, alignment: .leading, spacing: 8) {
            ForEach(Facility.allCases) { facility in
                let isOn = selection.contains(facility)
                Button {
                    if isOn { selection.remove(facility) } else { selection.insert(facility) }
                } label: {
                    Label(facility.label, systemImage: facility.symbol)
                        .font(.footnote)
                        .lineLimit(2)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(isOn ? Color.accentColor.opacity(0.2) : Color(.tertiarySystemFill),
                                    in: Capsule())
                        .foregroundStyle(isOn ? Color.accentColor : Color.primary)
                }
                // Plain style so each chip gets its own tap inside the Form row.
                .buttonStyle(.plain)
            }
        }
    }
}

struct RatingPicker: View {
    @Binding var rating: Int

    var body: some View {
        HStack(spacing: 10) {
            ForEach(1...5, id: \.self) { star in
                Button {
                    rating = (rating == star) ? 0 : star
                } label: {
                    Image(systemName: star <= rating ? "star.fill" : "star")
                        .font(.title2)
                        .foregroundStyle(star <= rating ? .yellow : .secondary)
                }
                .buttonStyle(.plain)
            }
            Spacer()
        }
    }
}

struct CameraPicker: UIViewControllerRepresentable {
    var onImage: (UIImage) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CameraPicker
        init(_ parent: CameraPicker) { self.parent = parent }

        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage { parent.onImage(image) }
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }
}
