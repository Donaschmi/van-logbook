import SwiftUI
import SwiftData
import MapKit

/// A picture of the trip so far, to post or send: the route and a few numbers.
struct TripSummaryView: View {
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Stay.date) private var stays: [Stay]
    @Query(sort: \VanEntry.date) private var vanEntries: [VanEntry]
    @Query(sort: \Expense.date) private var expenses: [Expense]
    /// Off until asked for: not everyone wants to post what they spend.
    @State private var showSpend = false
    @State private var map: UIImage?
    @State private var picture: UIImage?

    private var route: [CLLocationCoordinate2D] { stays.filter(\.hasLocation).map(\.coordinate) }

    private var spend: Double {
        stays.reduce(0) { $0 + $1.cost } + vanEntries.reduce(0) { $0 + $1.cost } + expenses.reduce(0) { $0 + $1.cost }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    if let picture {
                        Image(uiImage: picture)
                            .resizable()
                            .scaledToFit()
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .accessibilityLabel("Trip summary picture")
                        Toggle("Show what the trip cost", isOn: $showSpend)
                        ShareLink(item: Image(uiImage: picture), preview: SharePreview("Tiki Tour", image: Image(uiImage: picture))) {
                            Label("Share the picture", systemImage: "square.and.arrow.up")
                                .frame(maxWidth: .infinity, minHeight: 32)
                        }
                        .buttonStyle(.borderedProminent)
                    } else {
                        ProgressView().frame(maxWidth: .infinity, minHeight: 300)
                    }
                }
                .padding()
            }
            .navigationTitle("Trip summary")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .task {
                map = await TripMap.snapshot(of: route)
                render()
            }
            .onChange(of: showSpend) { _, _ in render() }
        }
    }

    private func render() {
        let card = TripCard(stays: stays, route: route, map: map,
                            distance: VanStats(vanEntries).distance, spend: showSpend ? spend : nil)
        let renderer = ImageRenderer(content: card)
        renderer.scale = 3
        picture = renderer.uiImage
    }
}

/// The map behind the route, and where a spot falls on it.
enum TripMap {
    static let size = CGSize(width: 360, height: 290)

    /// The whole route with room around it. Never closer than about 200 km across,
    /// so a short trip doesn't show exactly where someone sleeps.
    static func rect(for route: [CLLocationCoordinate2D]) -> MKMapRect {
        let points = route.map(MKMapPoint.init)
        guard let first = points.first else { return MKMapRect.world }
        let box = points.dropFirst().reduce(MKMapRect(origin: first, size: MKMapSize())) {
            $0.union(MKMapRect(origin: $1, size: MKMapSize()))
        }
        let minimum = 200_000 * MKMapPointsPerMeterAtLatitude(route[0].latitude)
        let aspect = size.width / size.height
        var width = max(box.width * 1.3, minimum)
        var height = max(box.height * 1.3, minimum / aspect)
        if width / height > aspect { height = width / aspect } else { width = height * aspect }
        return MKMapRect(x: box.midX - width / 2, y: box.midY - height / 2, width: width, height: height)
    }

    static func position(of coordinate: CLLocationCoordinate2D, in rect: MKMapRect) -> CGPoint {
        let point = MKMapPoint(coordinate)
        return CGPoint(x: (point.x - rect.minX) / rect.width * size.width,
                       y: (point.y - rect.minY) / rect.height * size.height)
    }

    /// Nil without signal: the card then draws the route on a plain background.
    @MainActor
    static func snapshot(of route: [CLLocationCoordinate2D]) async -> UIImage? {
        guard !route.isEmpty else { return nil }
        let options = MKMapSnapshotter.Options()
        options.mapRect = rect(for: route)
        options.size = size
        options.traitCollection = UITraitCollection { traits in
            traits.displayScale = 3
            traits.userInterfaceStyle = .light
        }
        let configuration = MKStandardMapConfiguration(emphasisStyle: .muted)
        configuration.pointOfInterestFilter = .excludingAll
        options.preferredConfiguration = configuration
        let snapshotter = MKMapSnapshotter(options: options)
        return await withCheckedContinuation { continuation in
            // Whichever comes first answers, and only once.
            var waiting = true
            func answer(_ image: UIImage?) {
                guard waiting else { return }
                waiting = false
                continuation.resume(returning: image)
            }
            snapshotter.start(with: .main) { snapshot, _ in answer(snapshot?.image) }
            DispatchQueue.main.asyncAfter(deadline: .now() + 8) {
                guard waiting else { return }
                snapshotter.cancel()
                answer(nil)
            }
        }
    }
}

/// Drawn at 360 × 450 points and exported three times larger (1080 × 1350).
private struct TripCard: View {
    let stays: [Stay]
    let route: [CLLocationCoordinate2D]
    let map: UIImage?
    let distance: Int?
    let spend: Double?

    private struct Fact: Identifiable {
        let value: String
        let label: String
        var id: String { label }
    }

    private var facts: [Fact] {
        var facts = [
            Fact(value: stays.count.formatted(), label: String(localized: "nights")),
            Fact(value: stays.filter { $0.cost == 0 }.count.formatted(), label: String(localized: "free nights")),
        ]
        if let distance { facts.append(Fact(value: distance.formatted(), label: "km")) }
        if let spend {
            facts.append(Fact(value: spend.formatted(.currency(code: "NZD").precision(.fractionLength(0))), label: String(localized: "spent")))
        } else {
            let regions = Set(stays.map(\.region).filter { !$0.isEmpty }).count
            facts.append(Fact(value: regions.formatted(), label: String(localized: "regions")))
        }
        return facts
    }

    private var dates: String {
        guard let first = stays.first?.date, let last = stays.last?.date else { return "" }
        return (first..<max(first, last)).formatted(date: .abbreviated, time: .omitted)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack {
                if let map {
                    Image(uiImage: map).resizable()
                } else {
                    TutorialColor.night
                }
                Canvas { context, _ in
                    let rect = TripMap.rect(for: route)
                    let points = route.map { TripMap.position(of: $0, in: rect) }
                    var line = Path()
                    line.addLines(points)
                    context.stroke(line, with: .color(TutorialColor.orange), style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                    for point in points {
                        let dot = Path(ellipseIn: CGRect(x: point.x - 4, y: point.y - 4, width: 8, height: 8))
                        context.fill(dot, with: .color(.white))
                        context.stroke(dot, with: .color(TutorialColor.orange), lineWidth: 2)
                    }
                }
            }
            .frame(width: TripMap.size.width, height: TripMap.size.height)

            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("My tiki tour of New Zealand").font(.system(size: 20, weight: .bold)).foregroundStyle(TutorialColor.sun)
                    Text(dates).font(.system(size: 13)).foregroundStyle(.white.opacity(0.75))
                }
                HStack(alignment: .top, spacing: 8) {
                    ForEach(facts) { fact in
                        VStack(alignment: .leading, spacing: 1) {
                            Text(fact.value).font(.system(size: 22, weight: .bold)).foregroundStyle(.white)
                            Text(fact.label).font(.system(size: 12)).foregroundStyle(.white.opacity(0.75))
                        }
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                Spacer(minLength: 0)
                Text(verbatim: "Tiki Tour: Van Life Logbook").font(.system(size: 11)).foregroundStyle(.white.opacity(0.6))
            }
            .padding(16)
        }
        .frame(width: 360, height: 450, alignment: .top)
        .background(TutorialColor.night)
        .environment(\.dynamicTypeSize, .large)
    }
}
