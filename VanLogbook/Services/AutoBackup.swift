import Foundation
import SwiftData

/// Writes a full backup (photos included) into a folder the user picked once in
/// Files, e.g. in iCloud Drive, a few seconds after every change. Uses a
/// bookmark to the folder, so it needs no iCloud entitlement and works with a
/// free Apple ID.
@MainActor
final class AutoBackup: ObservableObject {
    static let shared = AutoBackup()
    static let fileName = "van-logbook-backup.json"

    @Published private(set) var folderName: String?
    @Published private(set) var lastBackup: Date?
    @Published private(set) var lastError: String?

    private let defaults = UserDefaults.standard
    private let bookmarkKey = "autoBackupFolderBookmark"
    private let lastBackupKey = "autoBackupLastDate"
    /// Set when a folder is picked, cleared after the first good write there. A
    /// freshly reinstalled app has an empty logbook, and picking the old folder
    /// must not replace the only good backup with it.
    private let keepExistingKey = "autoBackupKeepExisting"
    private var pending: Task<Void, Never>?

    var isOn: Bool { defaults.data(forKey: bookmarkKey) != nil }

    private init() {
        lastBackup = defaults.object(forKey: lastBackupKey) as? Date
        if let url = resolveFolder() { folderName = url.lastPathComponent }
    }

    /// Called with the folder URL from a `.fileImporter` for `.folder`.
    func setFolder(_ url: URL) {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        do {
            let bookmark = try url.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil)
            defaults.set(true, forKey: keepExistingKey)
            defaults.set(bookmark, forKey: bookmarkKey)
            folderName = url.lastPathComponent
            lastError = nil
        } catch {
            lastError = String(localized: "Couldn't remember that folder: \(error.localizedDescription)")
        }
    }

    func turnOff() {
        pending?.cancel()
        defaults.removeObject(forKey: bookmarkKey)
        folderName = nil
        lastError = nil
    }

    /// Debounced: several quick edits produce one write.
    func scheduleBackup(container: ModelContainer, delay: Duration = .seconds(3)) {
        guard isOn else { return }
        pending?.cancel()
        pending = Task { [weak self] in
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled else { return }
            await self?.backUpNow(container: container)
        }
    }

    func backUpNow(container: ModelContainer) async {
        guard let folder = resolveFolder() else {
            lastError = String(localized: "The backup folder can't be found any more. Pick it again.")
            return
        }
        do {
            let context = ModelContext(container)
            let stays = try context.fetch(FetchDescriptor<Stay>(sortBy: [SortDescriptor(\.date)]))
            let vanEntries = try context.fetch(FetchDescriptor<VanEntry>(sortBy: [SortDescriptor(\.date)]))
            let expenses = try context.fetch(FetchDescriptor<Expense>(sortBy: [SortDescriptor(\.date)]))
            let data = try LogbookFile.make(from: stays, vanEntries: vanEntries, expenses: expenses, includePhotos: true).data
            let target = folder.appendingPathComponent(Self.fileName)
            let keepExisting = defaults.bool(forKey: keepExistingKey)
            try await Task.detached(priority: .utility) {
                if keepExisting { try Self.keepCopy(of: target, in: folder) }
                try Self.write(data, to: target, in: folder)
            }.value
            if keepExisting { defaults.set(false, forKey: keepExistingKey) }
            let now = Date.now
            lastBackup = now
            defaults.set(now, forKey: lastBackupKey)
            lastError = nil
        } catch {
            lastError = String(localized: "Last backup failed: \(error.localizedDescription)")
        }
    }

    private func resolveFolder() -> URL? {
        guard let bookmark = defaults.data(forKey: bookmarkKey) else { return nil }
        var stale = false
        guard let url = try? URL(resolvingBookmarkData: bookmark, options: [], relativeTo: nil, bookmarkDataIsStale: &stale)
        else { return nil }
        if stale {
            let scoped = url.startAccessingSecurityScopedResource()
            if let fresh = try? url.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil) {
                defaults.set(fresh, forKey: bookmarkKey)
            }
            if scoped { url.stopAccessingSecurityScopedResource() }
        }
        return url
    }

    /// Copies a backup that is already in the folder to a dated file next to it.
    /// Throws if it exists but can't be read (e.g. still in iCloud while offline),
    /// so the caller never overwrites a backup it couldn't keep.
    nonisolated private static func keepCopy(of target: URL, in folder: URL) throws {
        let scoped = folder.startAccessingSecurityScopedResource()
        defer { if scoped { folder.stopAccessingSecurityScopedResource() } }
        var coordinationError: NSError?
        var result: Result<Data, Error>?
        NSFileCoordinator().coordinate(readingItemAt: target, options: [], error: &coordinationError) { url in
            result = Result { try Data(contentsOf: url) }
        }
        let existing: Data
        do {
            if let coordinationError { throw coordinationError }
            guard let result else { throw CocoaError(.fileReadUnknown) }
            existing = try result.get()
        } catch CocoaError.fileReadNoSuchFile, CocoaError.fileNoSuchFile {
            return
        }
        let stamp = DateFormatter()
        stamp.locale = Locale(identifier: "en_US_POSIX")
        stamp.dateFormat = "yyyy-MM-dd HH.mm.ss"
        let name = "van-logbook-backup kept \(stamp.string(from: .now)).json"
        try write(existing, to: folder.appendingPathComponent(name), in: folder)
    }

    /// Coordinated, atomic write so iCloud Drive and other providers see a whole file.
    nonisolated private static func write(_ data: Data, to target: URL, in folder: URL) throws {
        let scoped = folder.startAccessingSecurityScopedResource()
        defer { if scoped { folder.stopAccessingSecurityScopedResource() } }
        var coordinationError: NSError?
        var writeError: Error?
        NSFileCoordinator().coordinate(writingItemAt: target, options: .forReplacing, error: &coordinationError) { url in
            do { try data.write(to: url, options: .atomic) } catch { writeError = error }
        }
        if let error = coordinationError ?? writeError { throw error }
    }
}
