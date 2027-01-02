import SwiftUI
import SwiftData
import PhotosUI
import CoreLocation

/// Add or edit a van cost. For fuel, a photo of the pump screen or receipt fills
/// in total, litres and price; you always confirm before saving.
struct VanEntryEditorView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    let entry: VanEntry?

    @State private var kind: VanEntryKind
    @State private var date = Date.now
    /// Nil while the field is empty.
    @State private var costInput: Double?
    /// The cost the app worked out from litres and price, if any.
    @State private var filledCost: Double?
    @State private var odometer: Int?
    @State private var litres: Double?
    @State private var pricePerLitre: Double?
    @State private var fullTank = true
    @State private var missedFillBefore = false
    @State private var title = ""
    @State private var notes = ""
    @State private var placeName = ""
    @State private var coordinate: CLLocationCoordinate2D?
    @State private var hasWofExpiry = true
    @State private var wofExpiry = Calendar.current.date(byAdding: .year, value: 1, to: .now) ?? .now
    /// Off by default: the same entry type is used for insurance alone.
    @State private var hasRegoExpiry = false
    @State private var regoExpiry = Calendar.current.date(byAdding: .year, value: 1, to: .now) ?? .now
    @State private var hasSelfContainedExpiry = true
    @State private var selfContainedExpiry = Calendar.current.date(byAdding: .year, value: 4, to: .now) ?? .now
    @State private var rucValidToKm: Int?
    @State private var photoData: Data?

    @State private var receiptItem: PhotosPickerItem?
    @State private var odometerItem: PhotosPickerItem?
    @State private var cameraTarget: CameraTarget?
    @State private var scanning = false
    @State private var scanMessage: String?
    @State private var scanLooksRight = false
    @State private var odometerMessage: String?
    @State private var didLoad = false
    @StateObject private var locator = LocationFetcher()

    enum CameraTarget: String, Identifiable {
        case receipt, odometer
        var id: String { rawValue }
    }

    init(entry: VanEntry?, kind: VanEntryKind) {
        self.entry = entry
        _kind = State(initialValue: entry?.kind ?? kind)
    }

    private var cost: Double {
        get { costInput ?? 0 }
        nonmutating set { costInput = newValue == 0 ? nil : newValue }
    }

    private var cameraAvailable: Bool { UIImagePickerController.isSourceTypeAvailable(.camera) }

    var body: some View {
        NavigationStack {
            Form {
                if kind == .fuel { scanSection }

                Section {
                    if entry == nil {
                        Picker("Type", selection: $kind) {
                            ForEach(VanEntryKind.allCases) { k in
                                Label(k.label, systemImage: k.symbol).tag(k)
                            }
                        }
                    }
                    DatePicker("Date", selection: $date, displayedComponents: .date)
                    if kind != .fuel {
                        TextField(titlePlaceholder, text: $title)
                    }
                }

                if kind == .fuel { fuelSection }

                Section("Cost") {
                    HStack {
                        Text("NZ$").foregroundStyle(.secondary)
                        TextField("0", value: $costInput, format: DecimalInput())
                            .keyboardType(.decimalPad)
                    }
                }

                Section {
                    HStack {
                        TextField("Odometer", value: $odometer, format: .number.grouping(.automatic))
                            .keyboardType(.numberPad)
                        Text("km").foregroundStyle(.secondary)
                    }
                    PhotosPicker(selection: $odometerItem, matching: .images) {
                        Label("Read odometer from a photo", systemImage: "gauge.with.dots.needle.33percent")
                    }
                    if cameraAvailable {
                        Button {
                            cameraTarget = .odometer
                        } label: {
                            Label("Photograph the odometer", systemImage: "camera")
                        }
                    }
                } header: {
                    Text("Odometer")
                } footer: {
                    if let odometerMessage { Text(odometerMessage) }
                    else if kind == .fuel { Text("Needed for L/100 km and cost per km.") }
                }

                if kind == .wof {
                    Section {
                        Toggle("Has an expiry date", isOn: $hasWofExpiry)
                        if hasWofExpiry {
                            DatePicker("Valid until", selection: $wofExpiry, displayedComponents: .date)
                            LabeledContent("Valid for") {
                                HStack {
                                    Button("1 year") { setWofExpiry(years: 1) }
                                    Button("2 years") { setWofExpiry(years: 2) }
                                }
                                // Without a style of their own, a tap on the row presses both.
                                .buttonStyle(.bordered)
                            }
                        }
                    } header: {
                        Text("Warrant of fitness")
                    } footer: {
                        Text("You get a reminder 2 weeks before the WOF runs out, or the next morning if it's sooner than that.")
                    }
                }

                if kind == .insurance {
                    Section {
                        Toggle("Rego expiry date", isOn: $hasRegoExpiry)
                        if hasRegoExpiry {
                            DatePicker("Valid until", selection: $regoExpiry, displayedComponents: .date)
                        }
                    } header: {
                        Text("Rego")
                    } footer: {
                        Text("You get a reminder 2 weeks before the rego runs out, or the next morning if it's sooner than that.")
                    }
                }

                if kind == .selfContainment {
                    Section {
                        Toggle("Has an expiry date", isOn: $hasSelfContainedExpiry)
                        if hasSelfContainedExpiry {
                            DatePicker("Valid until", selection: $selfContainedExpiry, displayedComponents: .date)
                        }
                    } header: {
                        Text("Green warrant")
                    } footer: {
                        Text("Use the date on your warrant card: it lasts 4 years at most. You get a reminder 4 weeks before it runs out, or the next morning if it's sooner than that.")
                    }
                }

                if kind == .ruc {
                    Section {
                        HStack {
                            TextField("Valid to", value: $rucValidToKm, format: .number.grouping(.automatic))
                                .keyboardType(.numberPad)
                            Text("km").foregroundStyle(.secondary)
                        }
                    } header: {
                        Text("RUC licence")
                    } footer: {
                        Text("The odometer reading printed on the licence. You get a reminder around 500 km before it, estimated from your odometer readings.")
                    }
                }

                Section("Where") {
                    TextField(kind == .fuel ? String(localized: "Station") : String(localized: "Garage / place"), text: $placeName)
                    if let coordinate {
                        LabeledContent("GPS", value: String(format: "%.4f, %.4f", coordinate.latitude, coordinate.longitude))
                    }
                }

                if kind != .fuel {
                    Section("Receipt") { photoRows }
                }

                Section("Notes") {
                    TextField(kind == .service ? String(localized: "Oil, filters, what was done…") : String(localized: "Notes"), text: $notes, axis: .vertical)
                        .lineLimit(2...6)
                }
            }
            .navigationTitle(kind.label)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save", action: save) }
            }
            .keyboardDoneButton()
            .onAppear(perform: load)
            .onChange(of: receiptItem) { _, item in
                guard let item else { return }
                Task { await loadReceipt(item) }
            }
            .onChange(of: odometerItem) { _, item in
                guard let item else { return }
                Task { await loadOdometer(item) }
            }
            .onChange(of: litres) { _, _ in fillCost() }
            .onChange(of: pricePerLitre) { _, _ in fillCost() }
            .fullScreenCover(item: $cameraTarget) { target in
                CameraPicker { image in
                    Task {
                        switch target {
                        case .receipt: await useReceipt(image, original: nil)
                        case .odometer: await readOdometer(image)
                        }
                    }
                }
                .ignoresSafeArea()
            }
        }
    }

    // MARK: Sections

    private var scanSection: some View {
        Section {
            if cameraAvailable {
                Button {
                    cameraTarget = .receipt
                } label: {
                    Label("Scan pump screen or receipt", systemImage: "camera.viewfinder")
                        .font(.headline)
                }
            }
            PhotosPicker(selection: $receiptItem, matching: .images) {
                Label("Use a photo from the library", systemImage: "photo.on.rectangle")
            }
            if scanning {
                HStack { ProgressView(); Text("Reading the numbers…") }
            } else if let scanMessage {
                Label(scanMessage, systemImage: scanLooksRight ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                    .foregroundStyle(scanLooksRight ? .green : .orange)
                    .font(.footnote)
            }
            if let photoData, let image = UIImage(data: photoData) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(maxHeight: 180)
                    .frame(maxWidth: .infinity)
            }
        } footer: {
            Text("The numbers are read on the phone, no signal needed. Check them before saving. Receipts read more reliably than pump screens.")
        }
    }

    private var fuelSection: some View {
        Section("Fuel") {
            HStack {
                Text("Litres")
                Spacer()
                TextField("0.00", value: $litres, format: DecimalInput())
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
            }
            HStack {
                Text("Price per litre")
                Spacer()
                TextField("0.000", value: $pricePerLitre, format: DecimalInput(maxFractionDigits: 3))
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
            }
            Toggle("Filled to the top", isOn: $fullTank)
            Toggle("Missed a fill-up before this one", isOn: $missedFillBefore)
            if missedFillBefore {
                Text("The stretch before this fill is left out of L/100 km, so a forgotten receipt doesn't skew it.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            if let check = consistencyNote {
                Text(check).font(.footnote).foregroundStyle(.orange)
            }
        }
    }

    @ViewBuilder
    private var photoRows: some View {
        if let photoData, let image = UIImage(data: photoData) {
            Image(uiImage: image).resizable().scaledToFit().frame(maxHeight: 180).frame(maxWidth: .infinity)
        }
        PhotosPicker(selection: $receiptItem, matching: .images) {
            Label(photoData == nil ? "Add a photo" : "Replace photo", systemImage: "photo.on.rectangle")
        }
        if cameraAvailable {
            Button { cameraTarget = .receipt } label: { Label("Take photo", systemImage: "camera") }
        }
        if photoData != nil {
            Button("Remove photo", role: .destructive) { photoData = nil }
        }
    }

    private var titlePlaceholder: String {
        switch kind {
        case .service: String(localized: "e.g. Oil and filter change")
        case .repair: String(localized: "e.g. New brake pads")
        case .wof: String(localized: "e.g. WOF at VTNZ")
        case .ruc: String(localized: "e.g. 2,000 km RUC")
        case .insurance: String(localized: "e.g. Third party insurance")
        case .selfContainment: String(localized: "e.g. Green warrant inspection")
        default: String(localized: "What was it?")
        }
    }

    private var consistencyNote: String? {
        guard let l = litres, let p = pricePerLitre, l > 0, p > 0, cost > 0 else { return nil }
        let expected = l * p
        guard abs(expected - cost) > max(0.06, cost * 0.01) else { return nil }
        let litresText = l.formatted(.number.precision(.fractionLength(2)))
        let priceText = p.formatted(.number.precision(.fractionLength(3)))
        return String(localized: "\(litresText) L × \(priceText) = \(expected.formatted(.currency(code: "NZD"))), not \(cost.formatted(.currency(code: "NZD"))). Worth a check.")
    }

    // MARK: Actions

    private func load() {
        guard !didLoad else { return }
        didLoad = true
        if let entry {
            date = entry.date
            cost = entry.cost
            odometer = entry.odometer
            litres = entry.litres
            pricePerLitre = entry.pricePerLitre
            fullTank = entry.fullTank
            missedFillBefore = entry.missedFillBefore
            title = entry.title
            notes = entry.notes
            placeName = entry.placeName
            coordinate = entry.hasLocation ? CLLocationCoordinate2D(latitude: entry.latitude, longitude: entry.longitude) : nil
            hasWofExpiry = entry.wofExpiry != nil
            if let expiry = entry.wofExpiry { wofExpiry = expiry }
            hasRegoExpiry = entry.regoExpiry != nil
            if let expiry = entry.regoExpiry { regoExpiry = expiry }
            hasSelfContainedExpiry = entry.selfContainedExpiry != nil
            if let expiry = entry.selfContainedExpiry { selfContainedExpiry = expiry }
            rucValidToKm = entry.rucValidToKm
            photoData = entry.photoData
        } else {
            Task { await fetchLocation() }
        }
    }

    private func fetchLocation() async {
        guard let location = try? await locator.currentLocation() else { return }
        coordinate = location.coordinate
        if placeName.isEmpty, let name = await RegionResolver.resolve(location).placeName {
            placeName = name
        }
    }

    private func setWofExpiry(years: Int) {
        wofExpiry = Calendar.current.date(byAdding: .year, value: years, to: date) ?? wofExpiry
    }

    private func fillCost() {
        // The fields change with every key: follow until the price is complete,
        // but leave a cost that was typed or read from a receipt alone.
        if cost == 0 || cost == filledCost, let l = litres, let p = pricePerLitre, l > 0, p > 0 {
            cost = (l * p * 100).rounded() / 100
            filledCost = cost
        }
    }

    private func loadReceipt(_ item: PhotosPickerItem) async {
        defer { receiptItem = nil }
        guard let data = try? await item.loadTransferable(type: Data.self),
              let image = UIImage(data: data) else { return }
        await useReceipt(image, original: data)
    }

    private func useReceipt(_ image: UIImage, original: Data?) async {
        photoData = ImageTools.downscaledJPEG(image)
        if entry == nil, let original {
            // A library photo carries when and where it was taken.
            let metadata = PhotoMetadata(data: original)
            if let taken = metadata.date { date = taken }
            if let c = metadata.coordinate { coordinate = c }
        }
        guard kind == .fuel else { return }
        scanning = true
        defer { scanning = false }
        let lines = (try? await TextScanner.lines(in: image)) ?? []
        let reading = FuelTextParser.parse(lines: lines)
        apply(reading)
    }

    private func apply(_ reading: FuelReading) {
        if let t = reading.total { cost = t }
        if let l = reading.litres { litres = l }
        if let p = reading.pricePerLitre { pricePerLitre = p }
        let found = [reading.total, reading.litres, reading.pricePerLitre].compactMap { $0 }.count
        scanLooksRight = reading.consistent
        switch (reading.consistent, found) {
        case (true, _):
            scanMessage = String(localized: "Read total, litres and price, and they add up.")
        case (false, 0):
            scanMessage = String(localized: "Couldn't find the numbers. Try a closer photo without glare, or type them in.")
        default:
            scanMessage = String(localized: "Found \(found) of 3 numbers and they don't fully add up. Please check them.")
        }
    }

    private func loadOdometer(_ item: PhotosPickerItem) async {
        defer { odometerItem = nil }
        guard let data = try? await item.loadTransferable(type: Data.self),
              let image = UIImage(data: data) else { return }
        await readOdometer(image)
    }

    private func readOdometer(_ image: UIImage) async {
        odometerMessage = String(localized: "Reading the odometer…")
        let lines = (try? await TextScanner.lines(in: image)) ?? []
        if let km = FuelTextParser.odometer(lines: lines) {
            odometer = km
            odometerMessage = String(localized: "Read \(km.formatted()) km from the photo. Check it's right.")
        } else {
            odometerMessage = String(localized: "Couldn't read the odometer. Type it in instead.")
        }
    }

    private func save() {
        let target = entry ?? VanEntry()
        target.kind = kind
        target.date = date
        target.cost = max(0, cost)
        target.odometer = odometer
        target.litres = kind == .fuel ? litres : nil
        target.pricePerLitre = kind == .fuel ? pricePerLitre : nil
        target.fullTank = kind == .fuel ? fullTank : false
        target.missedFillBefore = kind == .fuel && missedFillBefore
        target.title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        target.notes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        target.placeName = placeName.trimmingCharacters(in: .whitespacesAndNewlines)
        target.latitude = coordinate?.latitude ?? 0
        target.longitude = coordinate?.longitude ?? 0
        target.wofExpiry = (kind == .wof && hasWofExpiry) ? wofExpiry : nil
        target.regoExpiry = (kind == .insurance && hasRegoExpiry) ? regoExpiry : nil
        target.selfContainedExpiry = (kind == .selfContainment && hasSelfContainedExpiry) ? selfContainedExpiry : nil
        target.rucValidToKm = kind == .ruc ? rucValidToKm : nil
        target.photoData = photoData
        if entry == nil { context.insert(target) }
        try? context.save()
        dismiss()
    }
}
