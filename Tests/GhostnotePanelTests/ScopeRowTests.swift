import Foundation
import GhostnoteEngine
import Testing
@testable import GhostnotePanel

@Suite("Scope row", .timeLimit(.minutes(1)))
struct ScopeRowTests {
    @Test("A found app scope shows the bundle identifier")
    func bundleID() {
        let scope = ContextScope(level: "app", state: .found(.app(.bundleID("com.apple.finder"))))

        #expect(ScopeRow(scope).text == "app  found  com.apple.finder")
    }

    @Test("A found app scope with no bundle shows the path")
    func path() {
        let scope = ContextScope(level: "app", state: .found(.app(.path("/opt/tool"))))

        #expect(ScopeRow(scope).text == "app  found  /opt/tool")
    }

    @Test("A found file scope shows the path")
    func file() throws {
        let key = try #require(FileKey(URL(fileURLWithPath: "/tmp")))
        let scope = ContextScope(level: "file", state: .found(.file(key)))

        #expect(ScopeRow(scope).text == "file  found  \(key.path)")
    }

    @Test("A found URL scope shows the string")
    func url() throws {
        let key = try #require(URLKey("https://example.com/a/"))
        let scope = ContextScope(level: "url", state: .found(.url(key)))

        #expect(ScopeRow(scope).text == "url  found  https://example.com/a")
    }

    @Test("A found title scope shows the title")
    func title() {
        let scope = ContextScope(level: "title", state: .found(.title(app: .bundleID("com.apple.finder"), title: "Documents")))

        #expect(ScopeRow(scope).text == "title  found  Documents")
    }

    @Test("A scope with no permission shows the state and no key")
    func noPermission() {
        let row = ScopeRow(ContextScope(level: "title", state: .noPermission))

        #expect(row.text == "title  noPermission")
        #expect(row.key == nil)
    }

    @Test("A scope with no strategy shows the state and no key")
    func noStrategy() {
        let row = ScopeRow(ContextScope(level: "file", state: .noStrategy))

        #expect(row.text == "file  noStrategy")
        #expect(row.key == nil)
    }

    @Test("The panel content says when the engine is stopped and when no chain has arrived")
    func words() {
        #expect(PanelContent.stopped.text == "The engine is stopped.")
        #expect(PanelContent.waiting.text == "No chain has arrived yet.")
    }

    @Test("The panel content has one row for each scope, widest first")
    func chain() {
        let chain = ContextChain(scopes: [
            ContextScope(level: "app", state: .found(.app(.bundleID("a.b")))),
            ContextScope(level: "title", state: .noStrategy),
        ])

        #expect(PanelContent(chain).text == "app  found  a.b\ntitle  noStrategy")
    }
}
