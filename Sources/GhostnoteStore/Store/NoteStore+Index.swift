import Foundation

// MARK: - Scanning the folders

extension NoteStore {
    /// Scans every folder and rebuilds the entries from the files, reading again only a file whose modification time or size changed.
    /// A file that is not a note is skipped and logged, and it is never rewritten.
    func refresh(force: Bool = false) {
        var next: [String: NoteIndex.Entry] = [:]
        for folder in self.folders {
            for url in NoteStore.markdownFiles(in: folder.url) {
                guard let stamp = NoteStore.stamp(of: url) else { continue }

                let path = url.path
                if force == false, let old = self.index.entries[path], old.folder == folder.url.path, old.fileModified == stamp.modified, old.size == stamp.size {
                    next[path] = old
                    continue
                }

                do {
                    let note = try self.load(url, in: folder)
                    next[path] = NoteIndex.Entry(
                        folder: folder.url.path,
                        id: note.id,
                        scope: note.scope,
                        key: note.key,
                        version: note.version,
                        fileModified: stamp.modified,
                        size: stamp.size
                    )
                    self.skipped[path] = nil
                } catch {
                    self.logSkipped(url, stamp: stamp.modified, reason: "\(error)")
                }
            }
        }

        if next != self.index.entries {
            self.index.entries = next
            self.index.save(to: self.indexDirectory)
        }
    }

    /// Reads and parses one note file.
    func load(_ url: URL, in folder: NoteFolder) throws -> Note {
        let text = try String(contentsOf: url, encoding: .utf8)
        return try Note(parsing: text, url: url, folder: folder)
    }

    /// Records the entry of a file that the store just wrote, so the next scan does not read it again.
    func record(_ note: Note) {
        guard let stamp = NoteStore.stamp(of: note.url) else { return }

        self.index.entries[note.url.path] = NoteIndex.Entry(
            folder: note.folder.url.path,
            id: note.id,
            scope: note.scope,
            key: note.key,
            version: note.version,
            fileModified: stamp.modified,
            size: stamp.size
        )
        self.index.save(to: self.indexDirectory)
    }

    private func logSkipped(_ url: URL, stamp: Double, reason: String) {
        guard self.skipped[url.path] != stamp else { return }

        self.skipped[url.path] = stamp
        NoteStore.logger.warning("Skipped \(url.path, privacy: .public), which is not a note: \(reason, privacy: .public)")
    }

    /// Lists the Markdown files below a folder, ordered by path.
    /// It builds each URL from the folder's own path and the entry names, because Foundation's own listings report `/private/var` where the engine's file keys say `/var`.
    /// It does not follow a symbolic link to a folder, so a link back up the tree cannot loop.
    static func markdownFiles(in folder: URL) -> [URL] {
        guard let names = try? FileManager.default.contentsOfDirectory(atPath: folder.path) else { return [] }

        var files: [URL] = []
        for name in names {
            let child = folder.appendingPathComponent(name)
            let type = (try? FileManager.default.attributesOfItem(atPath: child.path))?[.type] as? FileAttributeType
            if type == .typeDirectory {
                files.append(contentsOf: NoteStore.markdownFiles(in: child))
            } else if child.pathExtension.lowercased() == "md" {
                files.append(child)
            }
        }
        return files.sorted { $0.path < $1.path }
    }

    static func stamp(of url: URL) -> (modified: Double, size: Int)? {
        guard let values = try? url.resourceValues(forKeys: [.contentModificationDateKey, .fileSizeKey, .isRegularFileKey]) else { return nil }
        guard values.isRegularFile == true, let date = values.contentModificationDate, let size = values.fileSize else { return nil }
        return (date.timeIntervalSince1970, size)
    }
}
