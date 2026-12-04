import Foundation
import GhostnoteEngine
import os

/// The note store reads and writes notes as Markdown files in the folders it was given, for the engine's scope keys (R-005-05).
/// One actor owns the index and every file write, so two saves in one process never interleave.
/// It never rewrites a file that is not a note, and a save that finds a newer version on disk is refused.
public actor NoteStore {
    static let logger = Logger(subsystem: "ghostnote", category: "store")

    /// The directory of the index when a caller gives none, next to the manifests that the engine reads.
    public static var defaultIndexDirectory: URL {
        URL.applicationSupportDirectory.appendingPathComponent("Ghostnote")
    }

    let folders: [NoteFolder]
    let indexDirectory: URL
    let author: String
    let home: String
    var index: NoteIndex

    /// The modification time of each broken file at its last scan, so a broken file is logged once and not on every call.
    var skipped: [String: Double] = [:]

    /// `home` is the folder that the team path rule writes as `~`, and tests give a temporary one.
    /// A folder that does not exist yet is legal, and the store makes it at the first write.
    public init(
        folders: [NoteFolder],
        indexDirectory: URL = NoteStore.defaultIndexDirectory,
        author: String = NSFullUserName(),
        home: URL = FileManager.default.homeDirectoryForCurrentUser
    ) {
        self.folders = folders.map { NoteFolder(url: NoteStore.resolved($0.url), kind: $0.kind) }
        self.indexDirectory = indexDirectory
        self.author = author
        self.home = NoteStore.resolved(home).path
        self.index = NoteIndex.load(from: indexDirectory)
    }

    static func resolved(_ url: URL) -> URL {
        url.standardizedFileURL.resolvingSymlinksInPath()
    }
}
