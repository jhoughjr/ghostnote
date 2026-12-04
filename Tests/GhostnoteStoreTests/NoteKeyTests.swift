import Foundation
import GhostnoteEngine
import Testing
@testable import GhostnoteStore

@Suite("Note key and path", .timeLimit(.minutes(1)))
struct NoteKeyTests {
    @Test("Each scope gives its key text")
    func keyText() throws {
        let page = try #require(URLKey("https://example.com/a?x=1"))
        let file = try #require(FileKey(URL(fileURLWithPath: "/usr/lib")))

        #expect(NoteKey(.app(.bundleID("com.apple.Safari")), home: "/h").personal == "com.apple.Safari")
        #expect(NoteKey(.app(.path("/Applications/Tool.app")), home: "/h").personal == "/Applications/Tool.app")
        #expect(NoteKey(.title(app: .bundleID("a.B"), title: "Doc"), home: "/h").personal == "a.B :: Doc")
        #expect(NoteKey(.url(page), home: "/h").personal == page.string)
        #expect(NoteKey(.file(file), home: "/h").personal == "/usr/lib")
    }

    @Test("A URL key with no path is a site and any other is a page")
    func siteOrPage() throws {
        let site = try #require(URLKey("https://example.com/"))
        let page = try #require(URLKey("https://example.com/a"))

        #expect(NoteKey(.url(site), home: "/h").scope == .site)
        #expect(NoteKey(.url(page), home: "/h").scope == .url)
    }

    @Test("A path under home gets a tilde")
    func tilde() {
        #expect(NoteKey.tilde("/Users/j/a/b.txt", home: "/Users/j") == "~/a/b.txt")
        #expect(NoteKey.tilde("/Users/jx/a", home: "/Users/j") == "/Users/jx/a")
        #expect(NoteKey.expanded("~/a/b.txt", home: "/Users/j") == "/Users/j/a/b.txt")
    }

    @Test("Each scope kind gets its folder and file name")
    func fileNames() throws {
        let file = try #require(FileKey(URL(fileURLWithPath: "/usr/lib/libc.dylib")))
        let site = try #require(URLKey("https://Example.com"))
        let page = try #require(URLKey("https://example.com/Docs/Intro?lang=en"))

        let app = NotePath.place(for: .app(.bundleID("com.apple.Safari")), appDirectory: "Safari")
        let title = NotePath.place(for: .title(app: .bundleID("com.apple.Safari"), title: "My Doc: v2"), appDirectory: "Safari")

        #expect(app.directory == "apps/Safari" && app.stem == "Safari")
        #expect(title.directory == "apps/Safari" && title.stem == "my-doc-v2")
        #expect(NotePath.place(for: .url(site), appDirectory: nil).directory == "sites/example.com")
        #expect(NotePath.place(for: .url(site), appDirectory: nil).stem == "example.com")
        #expect(NotePath.place(for: .url(page), appDirectory: nil).stem == "docs-intro-lang-en")
        #expect(NotePath.place(for: .file(file), appDirectory: nil).directory == "files")
        #expect(NotePath.place(for: .file(file), appDirectory: nil).stem == "libc.dylib (lib)")
    }

    @Test("An app name comes from the bundle identifier or the bundle path")
    func appNames() {
        #expect(NotePath.appName(of: .bundleID("com.apple.dt.Xcode")) == "Xcode")
        #expect(NotePath.appName(of: .path("/Applications/My Tool.app")) == "My Tool")
    }
}
