import Foundation
import GhostnoteEngine
import Testing
@testable import GhostnoteStore

@Suite("Note store", .timeLimit(.minutes(1)))
struct NoteStoreTests {
    static let safari = ScopeKey.app(.bundleID("com.apple.Safari"))

    @Test("A created note reads back with its front matter")
    func createAndRead() async throws {
        let world = try TestFolders()
        defer { world.remove() }
        let store = world.store()

        let created = try await store.create(NoteStoreTests.safari, body: "Hello\n", in: world.personal)
        let found = await store.notes(for: NoteStoreTests.safari)

        #expect(found == [created])
        #expect(created.version == 1)
        #expect(created.scope == .app)
        #expect(created.key == "com.apple.Safari")
        #expect(created.author == "Tester")
        #expect(created.body == "Hello\n")
    }

    @Test("A save raises the version by one and keeps the id")
    func saveRaisesVersion() async throws {
        let world = try TestFolders()
        defer { world.remove() }
        let store = world.store()
        var note = try await store.create(NoteStoreTests.safari, body: "one", in: world.personal)

        note.body = "two"
        let saved = try await store.save(note)
        let again = try await store.save(saved)

        #expect(saved.id == note.id)
        #expect(saved.version == 2)
        #expect(again.version == 3)
        #expect(saved.created == note.created)
        #expect(await store.notes(for: NoteStoreTests.safari) == [again])
    }

    @Test("A save of an old version is refused and the caller gets the current note")
    func staleSave() async throws {
        let world = try TestFolders()
        defer { world.remove() }
        let store = world.store()
        let original = try await store.create(NoteStoreTests.safari, body: "one", in: world.personal)
        var other = original
        other.body = "from another tool"
        let current = try await store.save(other)

        var late = original
        late.body = "late"
        let failure = await #expect(throws: StoreError.self) {
            try await store.save(late)
        }

        #expect(failure == .stale(current: current))
        #expect(try String(contentsOf: original.url, encoding: .utf8).hasSuffix("from another tool"))
    }

    @Test("A note for a title goes beside its app note")
    func titleBesideApp() async throws {
        let world = try TestFolders()
        defer { world.remove() }
        let store = world.store()

        let app = try await store.create(NoteStoreTests.safari, body: "", in: world.personal)
        let title = try await store.create(.title(app: .bundleID("com.apple.Safari"), title: "My Doc: v2"), body: "", in: world.personal)

        #expect(app.url.path == world.personal.url.path + "/apps/Safari/Safari.md")
        #expect(title.url.path == world.personal.url.path + "/apps/Safari/my-doc-v2.md")
        #expect(title.key == "com.apple.Safari :: My Doc: v2")
    }

    @Test("A title note made first still goes under its app folder")
    func titleFirst() async throws {
        let world = try TestFolders()
        defer { world.remove() }
        let store = world.store()

        let title = try await store.create(.title(app: .bundleID("com.apple.Safari"), title: "Doc"), body: "", in: world.personal)
        let app = try await store.create(NoteStoreTests.safari, body: "", in: world.personal)

        #expect(title.url.deletingLastPathComponent() == app.url.deletingLastPathComponent())
    }

    @Test("Site, page and file notes get their kind folders")
    func siteAndFileNames() async throws {
        let world = try TestFolders()
        defer { world.remove() }
        let store = world.store()
        let site = try #require(URLKey("https://example.com"))
        let page = try #require(URLKey("https://example.com/Docs/Intro"))
        let file = try world.fileKey("work/plan.txt")

        let siteNote = try await store.create(.url(site), body: "", in: world.personal)
        let pageNote = try await store.create(.url(page), body: "", in: world.personal)
        let fileNote = try await store.create(.file(file), body: "", in: world.personal)

        let root = world.personal.url.path
        #expect(siteNote.scope == .site)
        #expect(siteNote.url.path == root + "/sites/example.com/example.com.md")
        #expect(pageNote.scope == .url)
        #expect(pageNote.url.path == root + "/sites/example.com/docs-intro.md")
        #expect(fileNote.scope == .file)
        #expect(fileNote.url.path == root + "/files/plan.txt (work).md")
        #expect(fileNote.key == file.path)
    }

    @Test("A name that is taken gets a number")
    func collisions() async throws {
        let world = try TestFolders()
        defer { world.remove() }
        let store = world.store()
        let app = ScopeKey.app(.bundleID("com.apple.Safari"))
        let other = ScopeKey.app(.bundleID("org.example.Safari"))
        let first = ScopeKey.title(app: .bundleID("com.apple.Safari"), title: "A b")
        let second = ScopeKey.title(app: .bundleID("com.apple.Safari"), title: "a-b!")

        let one = try await store.create(app, body: "", in: world.personal)
        let two = try await store.create(other, body: "", in: world.personal)
        let three = try await store.create(first, body: "", in: world.personal)
        let four = try await store.create(second, body: "", in: world.personal)

        #expect(one.url.lastPathComponent == "Safari.md")
        #expect(two.url.path.hasSuffix("/apps/Safari 2/Safari 2.md"))
        #expect(three.url.lastPathComponent == "a-b.md")
        #expect(four.url.lastPathComponent == "a-b 2.md")
        #expect(three.url.deletingLastPathComponent() == one.url.deletingLastPathComponent())
    }

    @Test("A second create for one key in one folder is refused")
    func createTwice() async throws {
        let world = try TestFolders()
        defer { world.remove() }
        let store = world.store()
        let first = try await store.create(NoteStoreTests.safari, body: "", in: world.personal)

        let failure = await #expect(throws: StoreError.self) {
            try await store.create(NoteStoreTests.safari, body: "", in: world.personal)
        }

        #expect(failure == .exists(first))
    }

    @Test("A front matter key the store does not know survives a save")
    func unknownKept() async throws {
        let world = try TestFolders()
        defer { world.remove() }
        let store = world.store()
        let note = try await store.create(NoteStoreTests.safari, body: "text", in: world.personal)
        let text = try String(contentsOf: note.url, encoding: .utf8)
        try text.replacingOccurrences(of: "\n---\n", with: "\ntags: [a, b]\ncolor: red\n---\n")
            .write(to: note.url, atomically: true, encoding: .utf8)
        let edited = try #require(await store.notes(for: NoteStoreTests.safari).first)

        var next = edited
        next.body = "changed"
        _ = try await store.save(next)

        let after = try String(contentsOf: note.url, encoding: .utf8)
        #expect(after.contains("tags: [a, b]\ncolor: red\n---\nchanged"))
        #expect(edited.unknownFrontMatter == ["tags: [a, b]", "color: red"])
    }

    @Test("A deleted index is rebuilt from the files and loses only the bookmarks")
    func indexRebuild() async throws {
        let world = try TestFolders()
        defer { world.remove() }
        let file = try world.fileKey("work/plan.txt")
        let first = world.store()
        let app = try await first.create(NoteStoreTests.safari, body: "", in: world.personal)
        let fileNote = try await first.create(.file(file), body: "", in: world.personal)
        try FileManager.default.removeItem(at: world.index)

        let second = world.store()

        #expect(await second.notes(for: NoteStoreTests.safari) == [app])
        #expect(await second.notes(for: .file(file)) == [fileNote])
        #expect(FileManager.default.fileExists(atPath: world.index.appendingPathComponent("index.json").path))
    }

    @Test("A note that a sync tool added is found after a rebuild")
    func indexSeesNewFile() async throws {
        let world = try TestFolders()
        defer { world.remove() }
        let store = world.store()
        _ = try await store.notes(for: NoteStoreTests.safari)
        let other = world.store()
        let made = try await other.create(NoteStoreTests.safari, body: "", in: world.personal)

        #expect(await store.notes(for: NoteStoreTests.safari) == [made])
    }

    @Test("A copy of a note file is returned beside the original")
    func duplicates() async throws {
        let world = try TestFolders()
        defer { world.remove() }
        let store = world.store()
        let note = try await store.create(NoteStoreTests.safari, body: "mine", in: world.personal)
        let copy = note.url.deletingLastPathComponent().appendingPathComponent("Safari (conflicted copy).md")
        try FileManager.default.copyItem(at: note.url, to: copy)

        let found = await store.notes(for: NoteStoreTests.safari)

        #expect(found.map(\.url.lastPathComponent) == ["Safari (conflicted copy).md", "Safari.md"])
        #expect(found.allSatisfy { $0.id == note.id })
    }

    @Test("A personal and a team folder hold separate notes for one key")
    func twoFolders() async throws {
        let world = try TestFolders()
        defer { world.remove() }
        let store = world.store(folders: [world.personal, world.team])

        let mine = try await store.create(NoteStoreTests.safari, body: "mine", in: world.personal)
        let ours = try await store.create(NoteStoreTests.safari, body: "ours", in: world.team)
        let found = await store.notes(for: NoteStoreTests.safari)

        #expect(mine.folder.kind == .personal)
        #expect(ours.folder.kind == .team)
        #expect(Set(found.map(\.body)) == ["mine", "ours"])
        #expect(mine.id != ours.id)
    }

    @Test("An absent team folder reads as empty and is made at the first write")
    func absentTeamFolder() async throws {
        let world = try TestFolders()
        defer { world.remove() }
        let store = world.store(folders: [world.personal, world.team])

        #expect(await store.notes(for: NoteStoreTests.safari).isEmpty)
        let note = try await store.create(NoteStoreTests.safari, body: "", in: world.team)

        #expect(FileManager.default.fileExists(atPath: note.url.path))
    }

    @Test("A write to a folder the store was not given is refused")
    func unknownFolder() async throws {
        let world = try TestFolders()
        defer { world.remove() }
        let store = world.store()

        await #expect(throws: StoreError.self) {
            try await store.create(NoteStoreTests.safari, body: "", in: world.team)
        }
        #expect(FileManager.default.fileExists(atPath: world.team.url.path) == false)
    }

    @Test("A file that is not a note is skipped and never rewritten")
    func brokenFileUntouched() async throws {
        let world = try TestFolders()
        defer { world.remove() }
        let plain = try world.write("# My own page\nno front matter\n", at: "personal/loose.md")
        let broken = try world.write("---\nghostnote: 1\nid: nope\n---\ntext\n", at: "personal/apps/Safari/Safari.md")
        let before = [try Data(contentsOf: plain), try Data(contentsOf: broken)]
        let store = world.store()

        #expect(await store.notes(for: NoteStoreTests.safari).isEmpty)
        let made = try await store.create(NoteStoreTests.safari, body: "new", in: world.personal)
        var edit = made
        edit.body = "edited"
        _ = try await store.save(edit)

        #expect(made.url.lastPathComponent == "Safari 2.md")
        #expect([try Data(contentsOf: plain), try Data(contentsOf: broken)] == before)
    }

    @Test("A save of a note whose file turned into a non-note is refused and the file stays")
    func saveOverBroken() async throws {
        let world = try TestFolders()
        defer { world.remove() }
        let store = world.store()
        let note = try await store.create(NoteStoreTests.safari, body: "", in: world.personal)
        try "not a note".write(to: note.url, atomically: true, encoding: .utf8)

        await #expect(throws: StoreError.self) {
            try await store.save(note)
        }
        #expect(try String(contentsOf: note.url, encoding: .utf8) == "not a note")
    }
}
