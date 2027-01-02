import SwiftUI
import SwiftData

/// Whether to show the tutorial by itself: once, and only on an empty logbook, so
/// someone updating from a version without it goes straight to their nights.
enum Tutorial {
    static let seenKey = "tutorialSeen"

    static func shouldShow(in context: ModelContext) -> Bool {
        guard !UserDefaults.standard.bool(forKey: seenKey) else { return false }
        let nights = try? context.fetchCount(FetchDescriptor<Stay>())
        let vanEntries = try? context.fetchCount(FetchDescriptor<VanEntry>())
        let expenses = try? context.fetchCount(FetchDescriptor<Expense>())
        return nights == 0 && vanEntries == 0 && expenses == 0
    }

    static func markSeen() { UserDefaults.standard.set(true, forKey: seenKey) }
}

/// A short tour of the app. Asks for no permission: each one is asked for when it's first needed.
struct TutorialView: View {
    /// Called on the last page by someone who wants to set up backups right away.
    let onSetUpBackup: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var page = 0

    private struct Page {
        let symbol: String?
        let title: LocalizedStringKey
        let text: LocalizedStringKey
    }

    private static let pages = [
        Page(symbol: nil,
             title: "Welcome to Tiki Tour",
             text: "A logbook for your van life in New Zealand. It works without signal, and there's no account to create."),
        Page(symbol: "book.closed.fill",
             title: "Log where you sleep",
             text: "Tap + in the Logbook tab each evening. GPS finds the spot, and you can add the price, the facilities and a photo. Your nights draw your route on the Map tab."),
        Page(symbol: "fuelpump.fill",
             title: "Look after the van",
             text: "In the Van tab, photograph a fuel receipt and the app reads the numbers. Log services, WOF, rego and RUC there too, and see what's due next."),
        Page(symbol: "externaldrive.fill",
             title: "Keep your logbook safe",
             text: "It's stored on this iPhone, and deleting the app erases it. Pick a backup folder once, ideally in iCloud Drive, and the app saves a copy there after every change."),
    ]

    private var isLast: Bool { page == Self.pages.count - 1 }

    var body: some View {
        GeometryReader { geometry in
            VStack(spacing: 0) {
                TutorialScene(page: page, pageCount: Self.pages.count)
                    .frame(height: geometry.size.height * sceneShare(of: geometry.size.height))
                    .animation(reduceMotion ? nil : .easeInOut(duration: 0.7), value: page)
                    .accessibilityHidden(true)

                TabView(selection: $page) {
                    ForEach(Self.pages.indices, id: \.self) { index in
                        text(for: Self.pages[index]).tag(index)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))

                controls
            }
        }
        .background(TutorialColor.night)
        .overlay(alignment: .topTrailing) {
            if !isLast {
                Button("Skip", action: finish)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(TutorialColor.night)
                    .padding(.horizontal, 20)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
        }
    }

    /// Less picture on small iPhones and with large text, so the words fit.
    private func sceneShare(of height: CGFloat) -> CGFloat {
        if typeSize.isAccessibilitySize { return 0.22 }
        return height < 700 ? 0.37 : 0.46
    }

    private func text(for page: Page) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if let symbol = page.symbol {
                    Image(systemName: symbol)
                        .font(.title)
                        .foregroundStyle(TutorialColor.orange)
                        .accessibilityHidden(true)
                }
                Text(page.title)
                    .font(.title.bold())
                    .foregroundStyle(TutorialColor.sun)
                    .accessibilityAddTraits(.isHeader)
                Text(page.text)
                    .font(.body)
                    .foregroundStyle(.white.opacity(0.85))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 28)
            .padding(.top, 20)
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    private var controls: some View {
        VStack(spacing: 14) {
            HStack(spacing: 8) {
                ForEach(Self.pages.indices, id: \.self) { index in
                    Capsule()
                        .fill(index == page ? TutorialColor.orange : .white.opacity(0.25))
                        .frame(width: index == page ? 22 : 8, height: 8)
                }
            }
            .animation(reduceMotion ? nil : .snappy, value: page)
            .accessibilityElement()
            .accessibilityLabel("Page \(page + 1) of \(Self.pages.count)")

            Button {
                if isLast { finish() } else { withAnimation(reduceMotion ? nil : .default) { page += 1 } }
            } label: {
                Text(isLast ? "Get started" : "Next")
                    .font(.headline)
                    .foregroundStyle(TutorialColor.night)
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .background(TutorialColor.orange, in: Capsule())
            }

            // Always laid out, so the other controls don't jump on the last page.
            Button("Set up backup") {
                onSetUpBackup()
                finish()
            }
            .font(.body.weight(.semibold))
            .foregroundStyle(TutorialColor.sun)
            .frame(minHeight: 44)
            .opacity(isLast ? 1 : 0)
            .disabled(!isLast)
            .accessibilityHidden(!isLast)
        }
        .padding(.horizontal, 28)
        .padding(.top, 8)
    }

    private func finish() {
        Tutorial.markSeen()
        dismiss()
    }
}

/// The app icon's colours. The tutorial looks the same in light and dark mode.
private enum TutorialColor {
    static let skyTop = Color(red: 1, green: 0.659, blue: 0.345)
    static let skyBottom = Color(red: 0.933, green: 0.455, blue: 0.271)
    static let sun = Color(red: 1, green: 0.922, blue: 0.706)
    static let orange = Color(red: 0.910, green: 0.478, blue: 0.204)
    static let plum = Color(red: 0.275, green: 0.204, blue: 0.361)
    static let night = Color(red: 0.157, green: 0.125, blue: 0.227)
    static let glass = Color(red: 0.475, green: 0.663, blue: 0.820)
    static let body = Color(red: 0.961, green: 0.961, blue: 0.937)
    static let tyre = Color(red: 0.122, green: 0.118, blue: 0.137)
}

/// The app icon's landscape. The hills slide past and the sun goes down as the pages turn.
private struct TutorialScene: View {
    let page: Int
    let pageCount: Int

    private var progress: Double { Double(page) / Double(max(1, pageCount - 1)) }

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            let groundHeight = size.height * 0.16
            let vanWidth = min(size.width * 0.5, size.height * 0.8)
            ZStack(alignment: .bottom) {
                LinearGradient(colors: [TutorialColor.skyTop, TutorialColor.skyBottom], startPoint: .top, endPoint: .bottom)
                // Dusk on the last page.
                LinearGradient(colors: [TutorialColor.night, TutorialColor.skyBottom], startPoint: .top, endPoint: .bottom)
                    .opacity(page == pageCount - 1 ? 1 : 0)
                Circle()
                    .fill(TutorialColor.sun)
                    .frame(width: size.height * 0.34)
                    .position(x: size.width * 0.5, y: size.height * (0.42 + 0.34 * progress))
                hills
                    .frame(width: size.width * 2, height: size.height * 0.48)
                    .offset(x: size.width * (0.5 - progress))
                    // Wider than the screen, but it mustn't widen the stack the sun is placed in.
                    .frame(width: size.width)
                    .padding(.bottom, groundHeight)
                TutorialColor.night.frame(height: groundHeight)
                van
                    .frame(width: vanWidth, height: vanWidth * 303 / 621)
                    .padding(.bottom, groundHeight * 0.35)
            }
            .frame(width: size.width, height: size.height)
            .clipped()
        }
        .ignoresSafeArea(edges: .top)
    }

    private var hills: some View {
        Canvas { context, size in
            let points: [(Double, Double)] = [
                (0, 0.55), (0.09, 0.25), (0.2, 0.75), (0.34, 0.02), (0.46, 0.62), (0.53, 0.4),
                (0.63, 0.8), (0.76, 0.12), (0.88, 0.66), (0.95, 0.38), (1, 0.55),
            ]
            var path = Path()
            path.move(to: CGPoint(x: 0, y: size.height))
            for (x, y) in points { path.addLine(to: CGPoint(x: x * size.width, y: y * size.height)) }
            path.addLine(to: CGPoint(x: size.width, y: size.height))
            path.closeSubpath()
            context.fill(path, with: .color(TutorialColor.plum))
        }
    }

    /// Same drawing as the app icon, in its own 621 × 303 units.
    private var van: some View {
        Canvas { context, size in
            context.scaleBy(x: size.width / 621, y: size.height / 303)
            let shell = UnevenRoundedRectangle(topLeadingRadius: 50, bottomLeadingRadius: 50, bottomTrailingRadius: 6, topTrailingRadius: 40)
                .path(in: CGRect(x: 0, y: 0, width: 621, height: 241))
            context.fill(shell, with: .color(TutorialColor.body))
            context.fill(Path(CGRect(x: 0, y: 140, width: 621, height: 31)), with: .color(TutorialColor.orange))
            for window in [CGRect(x: 50, y: 40, width: 121, height: 71), CGRect(x: 200, y: 40, width: 181, height: 71)] {
                context.fill(Path(roundedRect: window, cornerRadius: 16), with: .color(TutorialColor.glass))
            }
            var windscreen = Path()
            windscreen.addLines([CGPoint(x: 445, y: 30), CGPoint(x: 526, y: 30), CGPoint(x: 586, y: 121), CGPoint(x: 445, y: 121)])
            context.fill(windscreen, with: .color(TutorialColor.glass))
            for x in [120.0, 490.0] {
                context.fill(Path(ellipseIn: CGRect(x: x - 62, y: 178, width: 124, height: 124)), with: .color(TutorialColor.tyre))
                context.fill(Path(ellipseIn: CGRect(x: x - 27, y: 213, width: 54, height: 54)), with: .color(Color(white: 0.7)))
            }
        }
    }
}
