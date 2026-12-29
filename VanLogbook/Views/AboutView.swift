import SwiftUI

/// Privacy, help and version. Apple asks for the privacy policy to be easy to
/// reach from inside the app, not only on the App Store page.
struct AboutView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Link(destination: Website.privacy) {
                        Label("Privacy policy", systemImage: "hand.raised")
                    }
                    Link(destination: Website.support) {
                        Label("Help & contact", systemImage: "questionmark.circle")
                    }
                } footer: {
                    Text("Your logbook stays on this iPhone, and in the backups you choose to make. There is no account, no ads and no tracking. When you're online, Apple's services load the map and look up place names from a spot's position.")
                }

                Section {
                    LabeledContent("Version", value: Self.version)
                }
            }
            .navigationTitle("About & privacy")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }

    private static var version: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "–"
        let build = info?["CFBundleVersion"] as? String ?? "–"
        return "\(version) (\(build))"
    }
}

/// Pages in `docs/`, served by GitHub Pages, in the language the app is shown in.
enum Website {
    private static let base = URL(string: "https://donaschmi.github.io/van-logbook/")!
    private static var isFrench: Bool { Bundle.main.preferredLocalizations.first?.hasPrefix("fr") == true }

    static var privacy: URL { page("privacy") }
    static var support: URL { page("support") }

    private static func page(_ name: String) -> URL {
        base.appending(path: isFrench ? "fr/\(name)/" : "\(name)/")
    }
}
