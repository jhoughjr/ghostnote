import Foundation
import Testing
@testable import GhostnoteStore

@Suite("Note file", .timeLimit(.minutes(1)))
struct NoteFileTests {
    static let folder = NoteFolder(url: URL(fileURLWithPath: "/tmp/notes"), kind: .personal)
    static let url = URL(fileURLWithPath: "/tmp/notes/apps/Safari/Safari.md")

    @Test("A note survives a render and a parse")
    func roundTrip() throws {
        let note = Note(
            id: UUID(),
            version: 3,
            scope: .title,
            key: "com.apple.Safari :: A \"quoted\": title",
            portable: "github.com/jimmy/ghostnote#README.md",
            author: "Jimmy",
            created: Date(timeIntervalSince1970: 1_000_000),
            modified: Date(timeIntervalSince1970: 2_000_000),
            body: "# Heading\n\nText\n",
            folder: NoteFileTests.folder,
            url: NoteFileTests.url,
            unknownFrontMatter: ["tags: [a, b]", "  - indented"]
        )

        let parsed = try Note(parsing: note.rendered(), url: NoteFileTests.url, folder: NoteFileTests.folder)

        #expect(parsed == note)
    }

    @Test("A file with no front matter is not a note")
    func noFrontMatter() {
        #expect(throws: NoteFileError.noFrontMatter) {
            try Note(parsing: "# Just text\n", url: NoteFileTests.url, folder: NoteFileTests.folder)
        }
    }

    @Test("A front matter with no closing line is not a note")
    func unterminated() {
        #expect(throws: NoteFileError.unterminated) {
            try Note(parsing: "---\nghostnote: 1\n", url: NoteFileTests.url, folder: NoteFileTests.folder)
        }
    }

    @Test("A format number other than 1 is not a note")
    func unknownFormat() {
        let text = "---\nghostnote: 2\n---\n"
        #expect(throws: NoteFileError.unknownFormat("2")) {
            try Note(parsing: text, url: NoteFileTests.url, folder: NoteFileTests.folder)
        }
    }

    @Test("A missing field is named")
    func missingField() {
        let text = "---\nghostnote: 1\nid: \(UUID().uuidString)\n---\n"
        #expect(throws: NoteFileError.missing("version")) {
            try Note(parsing: text, url: NoteFileTests.url, folder: NoteFileTests.folder)
        }
    }

    @Test("A file with Windows line ends parses")
    func windowsLineEnds() throws {
        let text = [
            "---",
            "ghostnote: 1",
            "id: \(UUID().uuidString)",
            "version: 1",
            "scope: app",
            "key: com.apple.Safari",
            "author: Jimmy",
            "created: 2026-11-29T10:00:00Z",
            "modified: 2026-11-29T10:00:00Z",
            "---",
            "Body",
        ].joined(separator: "\r\n")

        let note = try Note(parsing: text, url: NoteFileTests.url, folder: NoteFileTests.folder)

        #expect(note.key == "com.apple.Safari")
        #expect(note.body == "Body")
    }
}
