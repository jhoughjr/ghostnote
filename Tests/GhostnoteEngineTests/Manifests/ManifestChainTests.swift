import Foundation
import Testing
@testable import GhostnoteEngine

@Suite("Manifest chains", .timeLimit(.minutes(1)))
struct ManifestChainTests {
    static let app = AppIdentity.bundleID("com.example.editor")
    static let appScope = ContextScope(level: "app", state: .found(.app(ManifestChainTests.app)))

    static func reading(trusted: Bool = true, document: String? = nil, url: String? = nil, title: String? = nil) -> FrontReading {
        FrontReading(app: ManifestChainTests.app, trusted: trusted, document: document, url: url, title: title)
    }

    static func manifests(_ entries: [ScopeEntry], sites: [SiteManifest] = []) -> ManifestSet {
        ManifestSet(
            apps: ["com.example.editor": AppManifest(bundleID: "com.example.editor", body: .scopes(entries))],
            sites: Dictionary(uniqueKeysWithValues: sites.map { ($0.host, $0) })
        )
    }

    static func script() -> ManifestSet {
        ManifestSet(
            apps: ["com.example.editor": AppManifest(bundleID: "com.example.editor", body: .script(URL(fileURLWithPath: "/tmp/page.js")))],
            sites: [:]
        )
    }

    static func page(_ string: String) -> ScopeState {
        .found(.url(URLKey(string)!))
    }

    static let project = ScopeEntry(level: "project", from: .title, kind: .title, match: #"^(.+?) - "#)
    static let file = ScopeEntry(level: "file", from: .document, kind: .file, match: nil)

    // MARK: Scopes manifests

    @Test("A scopes manifest gives its scopes under the app, widest first")
    func scopesInOrder() {
        let reading = ManifestChainTests.reading(document: "file:///usr/lib", title: "Notes - Editor")
        let chain = ChainBuilder.chain(for: reading, manifests: ManifestChainTests.manifests([ManifestChainTests.project, ManifestChainTests.file]))

        #expect(chain.scopes == [
            ManifestChainTests.appScope,
            ContextScope(level: "project", state: .found(.title(app: ManifestChainTests.app, title: "Notes"))),
            ContextScope(level: "file", state: .found(.file(FileKey(URL(fileURLWithPath: "/usr/lib"))!))),
        ])
    }

    @Test("A listed scope with no value is left out")
    func noValueLeftOut() {
        let reading = ManifestChainTests.reading(document: "file:///usr/lib", title: "No separator here")
        let chain = ChainBuilder.chain(for: reading, manifests: ManifestChainTests.manifests([ManifestChainTests.project, ManifestChainTests.file]))

        #expect(chain.scopes.map(\.level) == ["app", "file"])
    }

    @Test(
        "When no listed scope gives a value, the default applies",
        arguments: [
            ManifestChainTests.reading(title: "No separator here"),
            ManifestChainTests.reading(),
            ManifestChainTests.reading(document: "mailto:a@b.c", title: "No separator here"),
        ]
    )
    func defaultWhenNoneGives(reading: FrontReading) {
        let manifests = ManifestChainTests.manifests([ManifestChainTests.project, ManifestChainTests.file])

        #expect(ChainBuilder.chain(for: reading, manifests: manifests) == ChainBuilder.chain(for: reading))
    }

    @Test("Without the Accessibility grant, a scopes manifest gives the default, which shows the missing permission")
    func untrustedDefault() {
        let reading = ManifestChainTests.reading(trusted: false, document: "file:///usr/lib")
        let chain = ChainBuilder.chain(for: reading, manifests: ManifestChainTests.manifests([ManifestChainTests.file]))

        #expect(chain.scopes == [ManifestChainTests.appScope, ContextScope(level: "document", state: .noPermission)])
    }

    @Test("A file and a url scope are shared across apps, and a title scope stays under its app")
    func sharing() {
        let entries = [
            ScopeEntry(level: "file", from: .document, kind: .file, match: nil),
            ScopeEntry(level: "page", from: .url, kind: .url, match: nil),
            ScopeEntry(level: "title", from: .title, kind: .title, match: nil),
        ]
        let reading = ManifestChainTests.reading(document: "file:///usr/lib", url: "https://example.com/a", title: "T")
        let chain = ChainBuilder.chain(for: reading, manifests: ManifestChainTests.manifests(entries))

        #expect(chain.scopes.map(\.state) == [
            ManifestChainTests.appScope.state,
            .found(.file(FileKey(URL(fileURLWithPath: "/usr/lib"))!)),
            ManifestChainTests.page("https://example.com"),
            ManifestChainTests.page("https://example.com/a"),
            .found(.title(app: ManifestChainTests.app, title: "T")),
        ])
    }

    @Test("An app with no manifest gets the default chain")
    func noManifest() {
        let reading = ManifestChainTests.reading(title: "T")
        let other = ManifestSet(apps: ["com.other": AppManifest(bundleID: "com.other", body: .scopes([ManifestChainTests.file]))], sites: [:])

        #expect(ChainBuilder.chain(for: reading, manifests: other) == ChainBuilder.chain(for: reading))
    }

    @Test("A match with no capture value gives no scope")
    func matchWithoutValue() {
        let optional = ScopeEntry(level: "project", from: .title, kind: .title, match: "^(x)?y")
        let reading = ManifestChainTests.reading(title: "y")

        #expect(ChainBuilder.value(of: optional, in: reading) == nil)
    }

    // MARK: Script entries

    @Test("A script result gives its entries under the app, with or without the grant")
    func scriptEntries() {
        let entries = [
            ScriptEntry(level: "window", kind: .title, value: "W"),
            ScriptEntry(level: "page", kind: .url, value: "https://example.com/a"),
        ]
        let manifests = ManifestChainTests.script()

        for trusted in [true, false] {
            let chain = ChainBuilder.chain(for: ManifestChainTests.reading(trusted: trusted), manifests: manifests, script: entries)
            #expect(chain.scopes.map(\.level) == ["app", "window", "site", "page"])
        }
    }

    @Test("A failed script gives the default chain")
    func scriptFailed() {
        let reading = ManifestChainTests.reading(title: "T")

        #expect(ChainBuilder.chain(for: reading, manifests: ManifestChainTests.script(), script: nil) == ChainBuilder.chain(for: reading))
    }

    @Test("A script entry with a value that makes no key is left out")
    func scriptBadValue() {
        let entries = [
            ScriptEntry(level: "page", kind: .url, value: "about:blank"),
            ScriptEntry(level: "file", kind: .file, value: "relative/path"),
            ScriptEntry(level: "title", kind: .title, value: ""),
        ]
        let reading = ManifestChainTests.reading(title: "T")
        let chain = ChainBuilder.chain(for: reading, manifests: ManifestChainTests.script(), script: entries)

        #expect(chain == ChainBuilder.chain(for: reading))
    }

    @Test("A script result parses when each entry has a level and exactly one value")
    func parsesScriptResult() throws {
        let data = Data(#"[{"level": "a", "url": "https://example.com"}, {"level": "b", "file": "/tmp/x"}, {"level": "c", "title": "T"}]"#.utf8)

        #expect(try ScriptEntry.parse(data) == [
            ScriptEntry(level: "a", kind: .url, value: "https://example.com"),
            ScriptEntry(level: "b", kind: .file, value: "/tmp/x"),
            ScriptEntry(level: "c", kind: .title, value: "T"),
        ])
    }

    @Test(
        "A script result with a broken entry is rejected whole",
        arguments: [
            "not json",
            #"{"level": "a", "url": "https://example.com"}"#,
            #"[{"url": "https://example.com"}]"#,
            #"[{"level": "", "url": "https://example.com"}]"#,
            #"[{"level": "a"}]"#,
            #"[{"level": "a", "url": "https://example.com", "title": "T"}]"#,
            #"[{"level": "a", "url": 3}]"#,
        ]
    )
    func rejectsScriptResult(text: String) {
        #expect(throws: ManifestError.self) {
            try ScriptEntry.parse(Data(text.utf8))
        }
    }

    // MARK: Site scope

    @Test("A web page gets a site scope just above the page, with no manifest")
    func siteScope() {
        let reading = ManifestChainTests.reading(url: "https://Sub.Example.com/a/b?x=1#f")
        let chain = ChainBuilder.chain(for: reading)

        #expect(chain.scopes == [
            ManifestChainTests.appScope,
            ContextScope(level: "site", state: ManifestChainTests.page("https://sub.example.com")),
            ContextScope(level: "document", state: ManifestChainTests.page("https://sub.example.com/a/b?x=1")),
        ])
    }

    @Test("A chain with no web page has no site scope")
    func noSite() {
        let reading = ManifestChainTests.reading(document: "file:///usr/lib", title: "T")

        #expect(ChainBuilder.chain(for: reading).scopes.map(\.level) == ["app", "document"])
    }

    @Test(
        "keepQuery drops every parameter that it does not list",
        arguments: [
            (["v", "list"], "https://youtube.com/watch?v=1&t=5&list=L&si=x", "https://youtube.com/watch?v=1&list=L"),
            (["v"], "https://youtube.com/watch?t=5", "https://youtube.com/watch"),
            ([], "https://youtube.com/watch?v=1", "https://youtube.com/watch"),
        ] as [([String], String, String)]
    )
    func keepQuery(keep: [String], address: String, expected: String) {
        let site = SiteManifest(host: "youtube.com", keepQuery: keep, pathSegments: nil)
        let chain = ChainBuilder.chain(
            for: ManifestChainTests.reading(url: address),
            manifests: ManifestChainTests.manifests([], sites: [site])
        )

        #expect(chain.scopes.last?.state == ManifestChainTests.page(expected))
    }

    @Test(
        "pathSegments keeps the first N path segments",
        arguments: [
            (1, "https://example.com/a/b/c?q=1", "https://example.com/a?q=1"),
            (2, "https://example.com/a/b/c", "https://example.com/a/b"),
            (5, "https://example.com/a/b", "https://example.com/a/b"),
            (0, "https://example.com/a/b", "https://example.com"),
        ] as [(Int, String, String)]
    )
    func pathSegments(count: Int, address: String, expected: String) {
        let site = SiteManifest(host: "example.com", keepQuery: nil, pathSegments: count)
        let chain = ChainBuilder.chain(
            for: ManifestChainTests.reading(url: address),
            manifests: ManifestChainTests.manifests([], sites: [site])
        )

        #expect(chain.scopes.last?.state == ManifestChainTests.page(expected))
    }

    @Test("A site manifest covers its subdomains, and the site scope keeps the exact host")
    func subdomainMatch() {
        let site = SiteManifest(host: "youtube.com", keepQuery: ["v"], pathSegments: nil)
        let chain = ChainBuilder.chain(
            for: ManifestChainTests.reading(url: "https://m.youtube.com/watch?v=1&t=5"),
            manifests: ManifestChainTests.manifests([], sites: [site])
        )

        #expect(chain.scopes.map(\.state) == [
            ManifestChainTests.appScope.state,
            ManifestChainTests.page("https://m.youtube.com"),
            ManifestChainTests.page("https://m.youtube.com/watch?v=1"),
        ])
    }

    @Test("A host that only ends in the same letters does not match")
    func lookalikeHost() {
        let site = SiteManifest(host: "tube.com", keepQuery: [], pathSegments: nil)
        let manifests = ManifestChainTests.manifests([], sites: [site])

        #expect(manifests.site(forHost: "youtube.com") == nil)
        #expect(manifests.site(forHost: "m.tube.com") == site)
    }

    @Test("The most specific host manifest wins")
    func mostSpecificHost() {
        let wide = SiteManifest(host: "example.com", keepQuery: [], pathSegments: nil)
        let narrow = SiteManifest(host: "docs.example.com", keepQuery: ["q"], pathSegments: nil)
        let manifests = ManifestChainTests.manifests([], sites: [wide, narrow])

        #expect(manifests.site(forHost: "a.docs.example.com") == narrow)
        #expect(manifests.site(forHost: "www.example.com") == wide)
    }

    @Test("A site manifest narrows the page of a manifest scope, and the site scope stays above it")
    func siteOverManifestScope() {
        let entries = [ScopeEntry(level: "page", from: .url, kind: .url, match: nil)]
        let site = SiteManifest(host: "example.com", keepQuery: [], pathSegments: 1)
        let reading = ManifestChainTests.reading(url: "https://example.com/a/b?x=1")
        let chain = ChainBuilder.chain(for: reading, manifests: ManifestChainTests.manifests(entries, sites: [site]))

        #expect(chain.scopes.map(\.level) == ["app", "site", "page"])
        #expect(chain.scopes.last?.state == ManifestChainTests.page("https://example.com/a"))
    }
}
