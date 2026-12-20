import SwiftUI
import SwiftData
import UniformTypeIdentifiers

/// Export the logbook as JSON (with photos it's a full backup) and restore it.
/// Matters on a free Apple ID: deleting the app deletes the logbook.
struct ExportView: View {
    let stays: [Stay]
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var includePhotos = true
    @State private var file: LogbookFile?
    @State private var errorMessage: String?
    @State private var showImporter = false
    @State private var importMessage: String?

    var body: some View {
        NavigationStack {
            Form {
                if !stays.isEmpty {
                    Section {
                        Toggle("Include photos", isOn: $includePhotos)
                        if let file {
                            ShareLink(item: file, preview: SharePreview("Van logbook (\(stays.count) nights)")) {
                                Label("Share \(ByteCountFormatter.string(fromByteCount: Int64(file.data.count), countStyle: .file)) file",
                                      systemImage: "square.and.arrow.up")
                            }
                        } else if let errorMessage {
                            Text(errorMessage).foregroundStyle(.red)
                        } else {
                            ProgressView()
                        }
                    } header: {
                        Text("Export")
                    } footer: {
                        Text("With photos it's a full backup: save it to Files or AirDrop it to your laptop. Without photos the file is small and easy to reuse for your blog.")
                    }
                }

                Section {
                    Button {
                        showImporter = true
                    } label: {
                        Label("Restore from backup file…", systemImage: "square.and.arrow.down")
                    }
                    if let importMessage {
                        Text(importMessage).font(.footnote)
                    }
                } header: {
                    Text("Restore")
                } footer: {
                    Text("Adds the nights from an exported file. Nights you already have are skipped, so restoring the same file twice is safe.")
                }

                Section {
                    Label("Reinstalling from Xcode when the 7-day signing runs out keeps your data. Deleting the app does not.",
                          systemImage: "info.circle")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Backup")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .onAppear(perform: build)
            .onChange(of: includePhotos) { _, _ in build() }
            .fileImporter(isPresented: $showImporter, allowedContentTypes: [.json]) { result in
                switch result {
                case .success(let url):
                    restore(from: url)
                case .failure(let error):
                    importMessage = "Couldn't open the file: \(error.localizedDescription)"
                }
            }
        }
    }

    private func build() {
        guard !stays.isEmpty else { return }
        do {
            file = try LogbookFile.make(from: stays, includePhotos: includePhotos)
            errorMessage = nil
        } catch {
            file = nil
            errorMessage = error.localizedDescription
        }
    }

    private func restore(from url: URL) {
        do {
            let summary = try LogbookImport.restore(from: url, into: context)
            importMessage = "Restored \(summary.added) night\(summary.added == 1 ? "" : "s")"
                + (summary.skipped > 0 ? ", skipped \(summary.skipped) already in your logbook." : ".")
        } catch is DecodingError {
            importMessage = "That file isn't a Van Logbook export."
        } catch {
            importMessage = "Restore failed: \(error.localizedDescription)"
        }
    }
}
