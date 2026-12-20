import GhostnoteEngine
import GhostnoteStore
import Testing

@Suite("Panel model", .timeLimit(.minutes(1)))
struct PanelModelTests {
    private static let app = ContextScope(level: "app", state: .found(.app(.bundleID("com.apple.Safari"))))

    private func page() throws -> ContextScope {
        let key = try #require(URLKey("https://example.com/a"))
        return ContextScope(level: "page", state: .found(.url(key)))
    }

    @Test("An app scope always gets a column")
    func appAlwaysShows() {
        let chain = ContextChain(scopes: [PanelModelTests.app])

        let model = PanelModel(chain: chain, kinds: [.personal])

        #expect(model.sections.count == 1)
        #expect(model.sections[0].kinds == [.personal])
        #expect(model.sections[0].detail == "com.apple.Safari")
    }

    @Test("Each deeper scope shows under the app, widest first")
    func chainOrder() throws {
        let chain = ContextChain(scopes: [PanelModelTests.app, try self.page()])

        let model = PanelModel(chain: chain, kinds: [.personal])

        #expect(model.sections.map(\.level) == ["app", "page"])
        #expect(model.sections[1].detail == "https://example.com/a")
    }

    @Test("With no team folder only personal columns show, and none is labelled")
    func personalOnly() {
        let chain = ContextChain(scopes: [PanelModelTests.app])

        let model = PanelModel(chain: chain, kinds: [.personal])

        #expect(model.labelsColumns == false)
    }

    @Test("With a team folder each found scope gets a personal and a team column, labelled")
    func personalAndTeam() {
        let chain = ContextChain(scopes: [PanelModelTests.app])

        let model = PanelModel(chain: chain, kinds: [.personal, .team])

        #expect(model.sections[0].kinds == [.personal, .team])
        #expect(model.labelsColumns)
    }

    @Test("A scope that reads no permission has no column and turns on the permission row")
    func noPermission() {
        let chain = ContextChain(scopes: [PanelModelTests.app, ContextScope(level: "document", state: .noPermission)])

        let model = PanelModel(chain: chain, kinds: [.personal])

        #expect(model.sections[1].kinds.isEmpty)
        #expect(model.sections[1].key == nil)
        #expect(model.showsPermissionRow)
    }

    @Test("A scope with no strategy has no column and no permission row")
    func noStrategy() {
        let chain = ContextChain(scopes: [PanelModelTests.app, ContextScope(level: "document", state: .noStrategy)])

        let model = PanelModel(chain: chain, kinds: [.personal])

        #expect(model.sections[1].detail == "no strategy")
        #expect(model.showsPermissionRow == false)
    }
}
