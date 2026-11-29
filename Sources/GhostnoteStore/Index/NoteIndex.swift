import Foundation
import os

/// The note index is the local list of the notes in the store's folders, with the bookmark data of each file note (G-10).
/// The folders hold the truth, so the store rebuilds the entries from them, and deleting the index file loses only the bookmarks.
struct NoteIndex: Codable, Sendable, Hashable {
    /// The index file name inside the index directory.
    static let fileName = "index.json"

    private static let logger = Logger(subsystem: "ghostnote", category: "store")

    /// One note file as the last scan saw it, with the modification time and size that tell the next scan whether to read the file again.
    struct Entry: Codable, Sendable, Hashable {
        var folder: String
        var id: UUID
        var scope: NoteScope
        var key: String
        var version: Int
        var fileModified: Double
        var size: Int
    }

    /// The entries by file path.
    var entries: [String: Entry] = [:]

    /// The bookmark data of file notes, by note id.
    var bookmarks: [String: Data] = [:]

    /// Reads the index file, and gives an empty index when the file is missing or damaged.
    static func load(from directory: URL) -> NoteIndex {
        let url = directory.appendingPathComponent(NoteIndex.fileName)
        guard let data = try? Data(contentsOf: url) else { return NoteIndex() }
        guard let index = try? JSONDecoder().decode(NoteIndex.self, from: data) else {
            NoteIndex.logger.warning("The index \(url.path, privacy: .public) is damaged, so the store starts a new one.")
            return NoteIndex()
        }
        return index
    }

    /// Writes the index file atomically, and logs a failure, because a lost index only costs a rescan.
    func save(to directory: URL) {
        let url = directory.appendingPathComponent(NoteIndex.fileName)
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.sortedKeys]
            try encoder.encode(self).write(to: url, options: .atomic)
        } catch {
            NoteIndex.logger.warning("The index \(url.path, privacy: .public) was not written: \(error.localizedDescription, privacy: .public)")
        }
    }
}
