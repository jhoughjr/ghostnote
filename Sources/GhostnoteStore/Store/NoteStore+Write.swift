import Foundation
import GhostnoteEngine

// MARK: - Creating and saving notes

extension NoteStore {
    /// Creates the first note for a key in the named folder, and refuses when that folder already holds one for the key.
    /// The file name is picked here and never changes, and a name that is taken gets a number.
    public func create(_ key: ScopeKey, body: String, in folder: NoteFolder) throws -> Note {
        let target = try self.target(for: folder)
        self.refresh()

        let noteKey = NoteKey(key, home: self.home)
        let text = noteKey.text(for: target.kind)
        let candidates = noteKey.candidates
        let existing = self.index.entries
            .filter { $0.value.folder == target.url.path && $0.value.scope == noteKey.scope && candidates.contains($0.value.key) }
            .keys
            .sorted()
        if let path = existing.first, let note = try? self.load(URL(fileURLWithPath: path), in: target) {
            throw StoreError.exists(note)
        }

        let place = NotePath.place(for: key, appDirectory: self.appDirectory(for: key, in: target))
        let directory = target.url.appendingPathComponent(place.directory)
        var url = directory.appendingPathComponent("\(place.stem).md")
        var number = 2
        while FileManager.default.fileExists(atPath: url.path) {
            url = directory.appendingPathComponent("\(place.stem) \(number).md")
            number += 1
        }

        let now = NoteStore.now()
        let note = Note(
            id: UUID(),
            version: 1,
            scope: noteKey.scope,
            key: text,
            portable: noteKey.portable,
            author: self.author,
            created: now,
            modified: now,
            body: body,
            folder: target,
            url: url,
            unknownFrontMatter: []
        )
        try self.writeFile(note)

        // Only a key that holds a path can be found again by a bookmark.
        if case .file(let file) = key, text == noteKey.personal || text == noteKey.tilde {
            self.index.bookmarks[note.id.uuidString] = try? file.bookmarkData()
        }
        let written = try self.load(url, in: target)
        self.record(written)
        return written
    }

    /// Saves the body of a note as the next version, and refuses when the file on disk has another version than the note.
    /// The refusal carries the note as it is on disk, and the file is left as it was.
    public func save(_ note: Note) throws -> Note {
        try self.write(note, rekey: nil)
    }

    /// Writes the next version of a note, with a new key when `rekey` is given.
    /// It reads the file first and keeps the unknown front matter that the file holds now, so a key added by another tool stays.
    func write(_ note: Note, rekey: (key: String, portable: String?)?) throws -> Note {
        let target = try self.target(for: note.folder)
        guard NoteStore.resolved(note.url).path.hasPrefix(target.url.path + "/") else { throw StoreError.outsideFolders(note.url) }

        let current: Note
        do {
            current = try self.load(note.url, in: target)
        } catch {
            throw StoreError.unreadable(note.url, reason: "\(error)")
        }
        guard current.id == note.id, current.version == note.version else { throw StoreError.stale(current: current) }

        let next = Note(
            id: current.id,
            version: current.version + 1,
            scope: current.scope,
            key: rekey?.key ?? current.key,
            portable: rekey == nil ? current.portable : rekey?.portable,
            author: current.author,
            created: current.created,
            modified: NoteStore.now(),
            body: note.body,
            folder: target,
            url: current.url,
            unknownFrontMatter: current.unknownFrontMatter
        )
        try self.writeFile(next)

        let written = try self.load(next.url, in: target)
        self.record(written)
        return written
    }
}

// MARK: - Helpers

extension NoteStore {
    /// Finds the store's own copy of a folder, so a write never goes to a folder the store was not given.
    func target(for folder: NoteFolder) throws -> NoteFolder {
        let path = NoteStore.resolved(folder.url).path
        guard let target = self.folders.first(where: { $0.url.path == path && $0.kind == folder.kind }) else {
            throw StoreError.unknownFolder(folder.url)
        }
        return target
    }

    /// Writes the file atomically, so a reader or a sync tool sees the old file or the new one and never half of it.
    /// Foundation cannot combine an atomic write with a refusal to overwrite, so a create checks the name first.
    func writeFile(_ note: Note) throws {
        do {
            try FileManager.default.createDirectory(at: note.url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data(note.rendered().utf8).write(to: note.url, options: .atomic)
        } catch {
            throw StoreError.writeFailed(note.url, reason: error.localizedDescription)
        }
    }

    /// The app folder name for an app or title note: the folder that already holds notes of this app, else the readable name with a number if another app has it.
    func appDirectory(for key: ScopeKey, in folder: NoteFolder) -> String? {
        let app: AppIdentity
        switch key {
        case .app(let identity): app = identity
        case .title(let identity, _): app = identity
        default: return nil
        }

        let appKey = NoteKey.text(of: app)
        let base = NotePath.appName(of: app)
        let prefix = folder.url.path + "/apps/"
        var number = 1
        while true {
            let name = number == 1 ? base : "\(base) \(number)"
            let owners = self.index.entries
                .filter { $0.key.hasPrefix(prefix + name + "/") && ($0.value.scope == .app || $0.value.scope == .title) }
                .map { NoteStore.appKey(of: $0.value) }
            if owners.isEmpty || owners.contains(appKey) {
                return name
            }
            number += 1
        }
    }

    /// The app key of an app or title entry, which is the part of a title key before ` :: `.
    static func appKey(of entry: NoteIndex.Entry) -> String {
        guard entry.scope == .title, let separator = entry.key.range(of: " :: ") else { return entry.key }
        return String(entry.key[..<separator.lowerBound])
    }

    /// The current time cut to whole seconds, which is all that the front matter dates hold.
    static func now() -> Date {
        Date(timeIntervalSince1970: Date().timeIntervalSince1970.rounded(.down))
    }
}
