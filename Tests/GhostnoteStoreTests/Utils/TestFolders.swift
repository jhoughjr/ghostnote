import Foundation
import GhostnoteEngine
import Testing
@testable import GhostnoteStore

/// A temporary world for one test: a personal folder, a team folder, an index directory, and a stand-in home folder, all under one root.
/// The root is resolved, so a path the store reports matches a path the test built.
struct TestFolders {
    let root: URL
    let personal: NoteFolder
    let team: NoteFolder
    let index: URL
    let home: URL

    init() throws {
        let base = FileManager.default.temporaryDirectory.appendingPathComponent("ghostnote-store-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        self.root = base.resolvingSymlinksInPath()
        self.personal = NoteFolder(url: self.root.appendingPathComponent("personal"), kind: .personal)
        self.team = NoteFolder(url: self.root.appendingPathComponent("team"), kind: .team)
        self.index = self.root.appendingPathComponent("index")
        self.home = self.root.appendingPathComponent("home")
        try FileManager.default.createDirectory(at: self.personal.url, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: self.home, withIntermediateDirectories: true)
    }

    func remove() {
        try? FileManager.default.removeItem(at: self.root)
    }

    /// Writes a file under the root, and makes its folders.
    @discardableResult
    func write(_ text: String, at relative: String) throws -> URL {
        let url = self.root.appendingPathComponent(relative)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try text.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    func fileKey(_ relative: String) throws -> FileKey {
        let url = try self.write("text", at: relative)
        return try #require(FileKey(url))
    }
}
