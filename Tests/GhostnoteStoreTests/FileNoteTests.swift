import Foundation
import GhostnoteEngine
import Testing
@testable import GhostnoteStore

@Suite("File notes", .timeLimit(.minutes(1)))
struct FileNoteTests {
    @Test("A moved file is found by its bookmark and the key is rewritten")
    func movedFile() async throws {
        let world = try TestFolders()
        defer { world.remove() }
        let store = world.store()
        let old = try world.fileKey("work/plan.txt")
        let created = try await store.create(.file(old), body: "plan notes", in: world.personal)
        let target = world.root.appendingPathComponent("archive/plan-final.txt")
        try FileManager.default.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.moveItem(at: URL(fileURLWithPath: old.path), to: target)
        let new = try #require(FileKey(target))

        let found = await store.notes(for: .file(new))

        #expect(found.count == 1)
        #expect(found.first?.id == created.id)
        #expect(found.first?.key == new.path)
        #expect(found.first?.version == 2)
        #expect(found.first?.body == "plan notes")
        #expect(await store.notes(for: .file(new)).first?.version == 2)
    }

    @Test("A file that never moved needs no bookmark lookup")
    func unmoved() async throws {
        let world = try TestFolders()
        defer { world.remove() }
        let store = world.store()
        let file = try world.fileKey("work/plan.txt")
        let created = try await store.create(.file(file), body: "", in: world.personal)
        let other = try world.fileKey("work/other.txt")

        #expect(await store.notes(for: .file(file)) == [created])
        #expect(await store.notes(for: .file(other)).isEmpty)
    }

    @Test("A team note for a file in a repository keys by the portable identity")
    func teamPortable() async throws {
        let world = try TestFolders()
        defer { world.remove() }
        try world.write("[remote \"origin\"]\n\turl = git@github.com:jhoughjr/ghostnote.git\n", at: "repo/.git/config")
        let file = try world.fileKey("repo/Sources/a.swift")
        let store = world.store(folders: [world.personal, world.team])

        let team = try await store.create(.file(file), body: "", in: world.team)
        let mine = try await store.create(.file(file), body: "", in: world.personal)

        #expect(team.key == "github.com/jhoughjr/ghostnote#Sources/a.swift")
        #expect(team.portable == team.key)
        #expect(mine.key == file.path)
        #expect(mine.portable == team.key)
        #expect(Set(await store.notes(for: .file(file)).map(\.id)) == [team.id, mine.id])
    }

    @Test("A team note found from another checkout of the same repository")
    func teamOtherCheckout() async throws {
        let world = try TestFolders()
        defer { world.remove() }
        let config = "[remote \"origin\"]\n\turl = https://github.com/jhoughjr/ghostnote.git\n"
        try world.write(config, at: "one/.git/config")
        try world.write(config, at: "two/.git/config")
        let first = try world.fileKey("one/README.md")
        let second = try world.fileKey("two/README.md")
        let store = world.store(folders: [world.team])

        let made = try await store.create(.file(first), body: "shared", in: world.team)

        #expect(await store.notes(for: .file(second)) == [made])
    }

    @Test("A team file note with no repository writes home as a tilde")
    func teamTilde() async throws {
        let world = try TestFolders()
        defer { world.remove() }
        let file = try world.fileKey("home/Documents/todo.txt")
        let store = world.store(folders: [world.personal, world.team])

        let team = try await store.create(.file(file), body: "", in: world.team)
        let mine = try await store.create(.file(file), body: "", in: world.personal)

        #expect(team.key == "~/Documents/todo.txt")
        #expect(team.portable == nil)
        #expect(mine.key == file.path)
        #expect(Set(await store.notes(for: .file(file)).map(\.id)) == [team.id, mine.id])
    }

    @Test("A team file note outside home keeps its full path")
    func teamOutsideHome() async throws {
        let world = try TestFolders()
        defer { world.remove() }
        let file = try world.fileKey("elsewhere/todo.txt")
        let store = world.store(folders: [world.team])

        let team = try await store.create(.file(file), body: "", in: world.team)

        #expect(team.key == file.path)
    }
}
