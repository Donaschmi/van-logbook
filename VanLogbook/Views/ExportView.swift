import SwiftUI
import SwiftData
import UniformTypeIdentifiers

/// Export the logbook as JSON (with photos it's a full backup) and restore it.
/// Matters because the data is only on the phone: deleting the app deletes the logbook.
struct ExportView: View {
    let stays: [Stay]
    @Environment(\.modelContext) private var context
    @Query(sort: \VanEntry.date) private var vanEntries: [VanEntry]
    @Query(sort: \Expense.date) private var expenses: [Expense]
    @Environment(\.dismiss) private var dismiss
    @State private var includePhotos = true
    @State private var file: LogbookFile?
    @State private var errorMessage: String?
    @State private var showImporter = false
    @State private var importMessage: String?
    /// One file importer for both pickers: SwiftUI only reliably supports one per view.
    @State private var pickingFolder = false
    @ObservedObject private var autoBackup = AutoBackup.shared

    var body: some View {
        NavigationStack {
            Form {
                autoBackupSection

                if !stays.isEmpty || !vanEntries.isEmpty || !expenses.isEmpty {
                    Section {
                        Toggle("Include photos", isOn: $includePhotos)
                        if let file {
                            ShareLink(item: file, preview: SharePreview("Tiki Tour (\(stays.count) nights, \(vanEntries.count + expenses.count) costs)")) {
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

                if !stays.isEmpty || !vanEntries.isEmpty || !expenses.isEmpty {
                    Section {
                        ShareLink(item: CostsTable(stays: stays, vanEntries: vanEntries, expenses: expenses),
                                  preview: SharePreview("tiki-tour-costs.csv")) {
                            Label("Share the costs as a spreadsheet", systemImage: "tablecells")
                        }
                    } footer: {
                        Text("A CSV file for Numbers, Excel or Google Sheets, with one line per night and per cost. It can't be restored: use the export above as a backup.")
                    }
                }

                Section {
                    Button {
                        pickingFolder = false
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
                    Label("Updating the app keeps your data. Deleting the app erases it, so export a backup first.",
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
            .fileImporter(isPresented: $showImporter,
                          allowedContentTypes: pickingFolder ? [.folder] : [.json]) { result in
                switch result {
                case .success(let url) where pickingFolder:
                    autoBackup.setFolder(url)
                    Task { await autoBackup.backUpNow(container: context.container) }
                case .success(let url):
                    restore(from: url)
                case .failure(let error):
                    importMessage = String(localized: "Couldn't open that: \(error.localizedDescription)")
                }
            }
        }
    }

    private var autoBackupSection: some View {
        Section {
            if let folder = autoBackup.folderName {
                LabeledContent("Folder", value: folder)
                if let last = autoBackup.lastBackup {
                    LabeledContent("Last backup", value: last.formatted(.relative(presentation: .named)))
                }
                Button {
                    Task { await autoBackup.backUpNow(container: context.container) }
                } label: {
                    Label("Back up now", systemImage: "arrow.clockwise")
                }
                Button("Change folder…") { chooseFolder() }
                Button("Turn off auto-backup", role: .destructive) { autoBackup.turnOff() }
            } else {
                Button {
                    chooseFolder()
                } label: {
                    Label("Choose a backup folder…", systemImage: "folder.badge.plus")
                }
            }
            if let error = autoBackup.lastError {
                Text(error).font(.footnote).foregroundStyle(.red)
            }
        } header: {
            Text("Auto-backup")
        } footer: {
            Text("Pick a folder once, ideally in iCloud Drive. After every change the app saves \(AutoBackup.fileName) there, photos included. If the folder already holds a backup, a dated copy of it is kept. To restore, use that file below.")
        }
    }

    private func chooseFolder() {
        pickingFolder = true
        showImporter = true
    }

    private func build() {
        guard !stays.isEmpty || !vanEntries.isEmpty || !expenses.isEmpty else { return }
        do {
            file = try LogbookFile.make(from: stays, vanEntries: vanEntries, expenses: expenses, includePhotos: includePhotos)
            errorMessage = nil
        } catch {
            file = nil
            errorMessage = error.localizedDescription
        }
    }

    private func restore(from url: URL) {
        do {
            let summary = try LogbookImport.restore(from: url, into: context)
            importMessage = summary.skipped > 0
                ? String(localized: "Added \(summary.added), skipped \(summary.skipped) already in your logbook.")
                : String(localized: "Added \(summary.added) to your logbook.")
        } catch is DecodingError {
            importMessage = String(localized: "That file isn't a Tiki Tour export.")
        } catch {
            importMessage = String(localized: "Restore failed: \(error.localizedDescription)")
        }
    }
}
