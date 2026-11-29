import Foundation
import Testing
@testable import GhostnoteEngine

@Suite("Manifests", .timeLimit(.minutes(1)))
struct ManifestTests {
    static let directory = URL(fileURLWithPath: "/tmp/manifests")

    static func parse(_ json: String) throws -> Manifest {
        try Manifest.parse(Data(json.utf8), directory: ManifestTests.directory)
    }

    @Test("An app manifest with scopes keeps each entry as written")
    func scopesForm() throws {
        let manifest = try ManifestTests.parse("""
        {"schema": 1, "bundleID": "com.example.editor", "scopes": [
            {"level": "project", "from": "AXTitle", "as": "title", "match": "^(.+?) - "},
            {"level": "file", "from": "AXDocument", "as": "file"}
        ]}
        """)

        #expect(manifest == .app(AppManifest(bundleID: "com.example.editor", body: .scopes([
            ScopeEntry(level: "project", from: .title, kind: .title, match: "^(.+?) - "),
            ScopeEntry(level: "file", from: .document, kind: .file, match: nil),
        ]))))
    }

    @Test("An app manifest with a script places the script beside the manifest")
    func scriptForm() throws {
        let manifest = try ManifestTests.parse(#"{"schema": 1, "bundleID": "com.example.browser", "script": "page.js"}"#)

        #expect(manifest == .app(AppManifest(bundleID: "com.example.browser", body: .script(ManifestTests.directory.appending(path: "page.js")))))
    }

    @Test("A site manifest keeps its rules and lowercases its host")
    func siteForm() throws {
        let manifest = try ManifestTests.parse(#"{"schema": 1, "host": "Example.COM", "keepQuery": ["v"], "pathSegments": 2}"#)

        #expect(manifest == .site(SiteManifest(host: "example.com", keepQuery: ["v"], pathSegments: 2)))
    }

    @Test("A site manifest needs no rule")
    func siteWithoutRules() throws {
        let manifest = try ManifestTests.parse(#"{"schema": 1, "host": "example.com"}"#)

        #expect(manifest == .site(SiteManifest(host: "example.com", keepQuery: nil, pathSegments: nil)))
    }

    @Test(
        "An invalid manifest throws",
        arguments: [
            ("not json", ManifestError.malformed("")),
            (#"{"bundleID": "com.a", "script": "a.js"}"#, .schema(nil)),
            (#"{"schema": 2, "bundleID": "com.a", "script": "a.js"}"#, .schema(2)),
            (#"{"schema": 1, "script": "a.js"}"#, .form),
            (#"{"schema": 1, "bundleID": "com.a", "host": "a.com"}"#, .form),
            (#"{"schema": 1, "bundleID": "", "script": "a.js"}"#, .missing("bundleID")),
            (#"{"schema": 1, "bundleID": "com.a"}"#, .noScopes),
            (#"{"schema": 1, "bundleID": "com.a", "scopes": []}"#, .noScopes),
            (#"{"schema": 1, "bundleID": "com.a", "scopes": [{"level": "d", "from": "AXURL", "as": "url"}], "script": "a.js"}"#, .bothBodies),
            (#"{"schema": 1, "bundleID": "com.a", "scopes": [{"from": "AXURL", "as": "url"}]}"#, .missing("level")),
            (#"{"schema": 1, "bundleID": "com.a", "scopes": [{"level": "d", "as": "url"}]}"#, .missing("from")),
            (#"{"schema": 1, "bundleID": "com.a", "scopes": [{"level": "d", "from": "AXURL"}]}"#, .missing("as")),
            (#"{"schema": 1, "bundleID": "com.a", "scopes": [{"level": "d", "from": "AXRole", "as": "url"}]}"#, .unknownValue(field: "from", value: "AXRole")),
            (#"{"schema": 1, "bundleID": "com.a", "scopes": [{"level": "d", "from": "AXURL", "as": "page"}]}"#, .unknownValue(field: "as", value: "page")),
            (#"{"schema": 1, "bundleID": "com.a", "scopes": [{"level": "d", "from": "AXURL", "as": "url", "match": "("}]}"#, .badMatch("(")),
            (#"{"schema": 1, "bundleID": "com.a", "scopes": [{"level": "d", "from": "AXURL", "as": "url", "match": "a+"}]}"#, .badMatch("a+")),
            (#"{"schema": 1, "bundleID": "com.a", "script": "../a.js"}"#, .scriptName("../a.js")),
            (#"{"schema": 1, "bundleID": "com.a", "script": "sub/a.js"}"#, .scriptName("sub/a.js")),
            (#"{"schema": 1, "bundleID": "com.a", "script": ""}"#, .scriptName("")),
            (#"{"schema": 1, "host": ""}"#, .missing("host")),
            (#"{"schema": 1, "host": "a.com", "pathSegments": -1}"#, .negativeSegments(-1)),
        ] as [(String, ManifestError)]
    )
    func invalid(json: String, expected: ManifestError) {
        do {
            _ = try ManifestTests.parse(json)
            Issue.record("The manifest \(json) parsed.")
        } catch let error as ManifestError {
            // A decoding failure carries the decoder's own text, so only the case is compared there.
            if case .malformed = expected, case .malformed = error { return }
            #expect(error == expected)
        } catch {
            Issue.record("The manifest \(json) threw \(error), which is not a ManifestError.")
        }
    }
}

// MARK: - The loader

@Suite("Manifest loader", .timeLimit(.minutes(1)))
struct ManifestLoaderTests {
    /// Makes a folder with the given files, and the caller removes it.
    static func folder(_ files: [String: String]) throws -> URL {
        let url = FileManager.default.temporaryDirectory.appending(path: "ghostnote-manifests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        for (name, text) in files {
            try Data(text.utf8).write(to: url.appending(path: name))
        }
        return url
    }

    static let appA = #"{"schema": 1, "bundleID": "com.a", "script": "bundled.js"}"#
    static let appB = #"{"schema": 1, "bundleID": "com.b", "script": "b.js"}"#
    static let userA = #"{"schema": 1, "bundleID": "com.a", "script": "user.js"}"#
    static let siteBundled = #"{"schema": 1, "host": "a.com", "pathSegments": 1}"#
    static let siteUser = #"{"schema": 1, "host": "a.com", "pathSegments": 2}"#

    @Test("A folder loads every valid file and skips the invalid ones")
    func loadsAndSkips() throws {
        let folder = try ManifestLoaderTests.folder([
            "a.json": ManifestLoaderTests.appA,
            "site.json": ManifestLoaderTests.siteBundled,
            "broken.json": "not json",
            "wrong.json": #"{"schema": 9, "host": "b.com"}"#,
            "note.txt": "not a manifest",
        ])
        defer { try? FileManager.default.removeItem(at: folder) }

        let set = ManifestSet(directory: folder)

        #expect(set.apps.keys.sorted() == ["com.a"])
        #expect(set.sites.keys.sorted() == ["a.com"])
    }

    @Test("A folder that does not exist gives an empty set")
    func missingFolder() {
        let set = ManifestSet(directory: URL(fileURLWithPath: "/tmp/ghostnote-no-such-folder-\(UUID().uuidString)"))

        #expect(set == ManifestSet.empty)
    }

    @Test("A user manifest replaces a bundled one with the same bundle identifier or host, and the rest stay")
    func userOverrides() throws {
        let bundled = try ManifestLoaderTests.folder([
            "a.json": ManifestLoaderTests.appA,
            "b.json": ManifestLoaderTests.appB,
            "site.json": ManifestLoaderTests.siteBundled,
        ])
        let user = try ManifestLoaderTests.folder([
            "a.json": ManifestLoaderTests.userA,
            "site.json": ManifestLoaderTests.siteUser,
        ])
        defer {
            try? FileManager.default.removeItem(at: bundled)
            try? FileManager.default.removeItem(at: user)
        }

        let set = ManifestSet.load(bundled: bundled, user: user)

        #expect(set.apps["com.a"]?.body == .script(user.appending(path: "user.js")))
        #expect(set.apps["com.b"]?.body == .script(bundled.appending(path: "b.js")))
        #expect(set.sites["a.com"]?.pathSegments == 2)
    }

    @Test("A missing user folder leaves the bundled manifests")
    func noUserFolder() throws {
        let bundled = try ManifestLoaderTests.folder(["a.json": ManifestLoaderTests.appA])
        defer { try? FileManager.default.removeItem(at: bundled) }

        let set = ManifestSet.load(bundled: bundled, user: nil)

        #expect(set.apps.keys.sorted() == ["com.a"])
    }
}

// MARK: - The bundled manifests

@Suite("Bundled manifests", .timeLimit(.minutes(1)))
struct BundledManifestTests {
    static let set = ManifestSet.load(
        bundled: Bundle.module.url(forResource: "Manifests", withExtension: nil),
        user: nil
    )

    @Test("The package ships the four manifests and nothing is skipped")
    func shipped() {
        #expect(BundledManifestTests.set.apps.keys.sorted() == ["com.apple.Safari", "com.apple.dt.Xcode", "com.google.Chrome"])
        #expect(BundledManifestTests.set.sites.keys.sorted() == ["youtube.com"])
    }

    @Test("Safari and Chrome name a script that exists beside the manifest", arguments: ["com.apple.Safari", "com.google.Chrome"])
    func browserScripts(bundleID: String) throws {
        guard case .script(let file)? = BundledManifestTests.set.apps[bundleID]?.body else {
            Issue.record("The manifest of \(bundleID) has no script.")
            return
        }
        #expect(FileManager.default.fileExists(atPath: file.path))
    }

    @Test("Xcode gives the project from the title and the file from the document")
    func xcode() {
        let reading = FrontReading(
            app: .bundleID("com.apple.dt.Xcode"),
            trusted: true,
            document: "file:///usr/lib",
            url: nil,
            title: "ghostnote \u{2014} Package.swift"
        )
        let chain = ChainBuilder.chain(for: reading, manifests: BundledManifestTests.set)

        #expect(chain.scopes.map(\.level) == ["app", "project", "file"])
        #expect(chain.scopes[1].state == .found(.title(app: .bundleID("com.apple.dt.Xcode"), title: "ghostnote")))
    }

    @Test("YouTube keeps v and list, for the site and its subdomains")
    func youtube() {
        let reading = FrontReading(app: .bundleID("com.example.other"), trusted: true, document: nil, url: "https://m.youtube.com/watch?v=1&t=5&list=L", title: nil)
        let chain = ChainBuilder.chain(for: reading, manifests: BundledManifestTests.set)

        #expect(chain.scopes.last?.state == .found(.url(URLKey("https://m.youtube.com/watch?v=1&list=L")!)))
    }
}
