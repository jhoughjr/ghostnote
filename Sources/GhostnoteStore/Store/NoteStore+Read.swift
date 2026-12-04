import Foundation
import GhostnoteEngine

// MARK: - Looking notes up

extension NoteStore {
    /// Returns every note for the key in every folder, ordered by path, so a sync tool's copy of a file is not hidden.
    /// A file note that is missing under its key is looked for by its bookmark, and the key of the note found is rewritten to the new path.
    public func notes(for key: ScopeKey) -> [Note] {
        self.refresh()

        let noteKey = NoteKey(key, home: self.home)
        let found = self.read(matching: noteKey)
        guard found.isEmpty, case .file(let file) = key else { return found }

        return self.recoverMoved(file, noteKey: noteKey)
    }

    /// Scans every folder again and keeps the bookmarks, which is the recovery for an index that fell behind the files.
    public func rebuildIndex() {
        self.refresh(force: true)
    }

    func read(matching noteKey: NoteKey) -> [Note] {
        let candidates = noteKey.candidates
        let paths = self.index.entries
            .filter { $0.value.scope == noteKey.scope && candidates.contains($0.value.key) }
            .keys
            .sorted()

        return paths.compactMap { path in
            guard let entry = self.index.entries[path], let folder = self.folders.first(where: { $0.url.path == entry.folder }) else { return nil }

            return try? self.load(URL(fileURLWithPath: path), in: folder)
        }
    }

    /// Finds the file notes whose bookmark now resolves to the path that was asked for, while the path in their key is gone.
    /// A note keyed by a portable identity never needs this, because that key does not hold a path.
    func recoverMoved(_ file: FileKey, noteKey: NoteKey) -> [Note] {
        var recovered: [Note] = []
        for path in self.index.entries.keys.sorted() {
            guard let entry = self.index.entries[path], entry.scope == .file, let data = self.index.bookmarks[entry.id.uuidString] else { continue }
            guard entry.key.hasPrefix("/") || entry.key.hasPrefix("~") else { continue }
            guard FileManager.default.fileExists(atPath: NoteKey.expanded(entry.key, home: self.home)) == false else { continue } // The old path still has a file.

            var stale = false
            guard let moved = try? URL(resolvingBookmarkData: data, options: [.withoutUI, .withoutMounting], relativeTo: nil, bookmarkDataIsStale: &stale) else {
                continue // The file is gone, or it sits on a volume that is not mounted.
            }
            guard FileKey(moved)?.path == file.path else { continue }
            guard let folder = self.folders.first(where: { $0.url.path == entry.folder }) else { continue }
            guard let note = try? self.load(URL(fileURLWithPath: path), in: folder) else { continue }

            let key = note.key.hasPrefix("~") ? (noteKey.tilde ?? file.path) : file.path
            do {
                let rewritten = try self.write(note, rekey: (key, noteKey.portable))
                self.index.bookmarks[rewritten.id.uuidString] = try? file.bookmarkData()
                self.index.save(to: self.indexDirectory)
                recovered.append(rewritten)
            } catch {
                NoteStore.logger.warning("The moved note \(path, privacy: .public) was found but not rewritten: \(error.localizedDescription, privacy: .public)")
            }
        }
        return recovered
    }
}
