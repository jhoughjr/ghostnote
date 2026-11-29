import Foundation
import Testing
@testable import GhostnoteStore

@Suite("Portable identity", .timeLimit(.minutes(1)))
struct PortableIdentityTests {
    @Test("Remotes in each common form give host and repository path")
    func remoteForms() {
        #expect(PortableIdentity.place(of: "git@github.com:jhoughjr/ghostnote.git") == "github.com/jhoughjr/ghostnote")
        #expect(PortableIdentity.place(of: "https://user:pw@GitHub.com/jhoughjr/ghostnote.git/") == "github.com/jhoughjr/ghostnote")
        #expect(PortableIdentity.place(of: "ssh://git@forge.example:2222/jimmy/ghostnote") == "forge.example/jimmy/ghostnote")
        #expect(PortableIdentity.place(of: "/Users/j/repos/ghostnote") == nil)
    }

    @Test("A file in a repository gets the identity from the origin remote")
    func repository() throws {
        let world = try TestFolders()
        defer { world.remove() }
        try world.write(PortableIdentityTests.config(origin: "git@github.com:jhoughjr/ghostnote.git"), at: "repo/.git/config")
        let file = try world.write("x", at: "repo/Sources/A/a.swift")

        #expect(PortableIdentity.identity(forPath: file.path) == "github.com/jhoughjr/ghostnote#Sources/A/a.swift")
    }

    @Test("A file in a worktree gets the identity of the main repository")
    func worktree() throws {
        let world = try TestFolders()
        defer { world.remove() }
        try world.write(PortableIdentityTests.config(origin: "https://github.com/jhoughjr/ghostnote.git"), at: "main/.git/config")
        try world.write("../..\n", at: "main/.git/worktrees/wt/commondir")
        try world.write("gitdir: \(world.root.path)/main/.git/worktrees/wt\n", at: "wt/.git")
        let file = try world.write("x", at: "wt/README.md")

        #expect(PortableIdentity.identity(forPath: file.path) == "github.com/jhoughjr/ghostnote#README.md")
    }

    @Test("A file with no repository or no origin has no identity")
    func none() throws {
        let world = try TestFolders()
        defer { world.remove() }
        try world.write("[core]\n\tbare = false\n", at: "repo/.git/config")
        let inRepo = try world.write("x", at: "repo/a.txt")
        let outside = try world.write("x", at: "plain/a.txt")

        #expect(PortableIdentity.identity(forPath: inRepo.path) == nil)
        #expect(PortableIdentity.identity(forPath: outside.path) == nil)
    }

    private static func config(origin: String) -> String {
        "[core]\n\tbare = false\n[remote \"origin\"]\n\turl = \(origin)\n\tfetch = +refs/heads/*:refs/remotes/origin/*\n"
    }
}
