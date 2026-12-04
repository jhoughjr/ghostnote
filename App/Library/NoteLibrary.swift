import AppKit
import GhostnoteEngine
import GhostnoteStore

/// The note library owns the note store for the folders in the settings, and makes a new store when the settings change.
/// The folder is the library: Finder opens it, and the user's sync tool syncs it.
@MainActor
final class NoteLibrary {
    private let settings: AppSettings

    private(set) var store: NoteStore

    var kinds: [FolderKind] {
        self.settings.folders.map(\.kind)
    }

    init(settings: AppSettings) {
        self.settings = settings
        self.store = NoteLibrary.makeStore(settings)
    }

    /// Makes the store again from the current settings, and a save still in flight on the old store finishes there.
    func reload() {
        self.store = NoteLibrary.makeStore(self.settings)
    }

    func folder(for kind: FolderKind) -> NoteFolder? {
        self.settings.folders.first { $0.kind == kind }
    }

    /// Returns the first note of each folder kind for the key, and a sync tool's second copy in one folder is left out.
    func notes(for key: ScopeKey) async -> [FolderKind: Note] {
        var found: [FolderKind: Note] = [:]
        for note in await self.store.notes(for: key) where found[note.folder.kind] == nil {
            found[note.folder.kind] = note
        }
        return found
    }

    /// Opens the personal folder in Finder, and makes it first so a new user does not see an error.
    func openInFinder() {
        let url = self.settings.personalFolder
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        NSWorkspace.shared.open(url)
    }

    private static func makeStore(_ settings: AppSettings) -> NoteStore {
        NoteStore(folders: settings.folders, indexDirectory: settings.indexDirectory, author: settings.author)
    }
}
