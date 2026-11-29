import Foundation
import Testing
@testable import GhostnoteEngine

@Suite("Engine scripts", .timeLimit(.minutes(1)))
struct ScriptEngineTests {
    static let script = URL(fileURLWithPath: "/tmp/page.js")
    static let manifests = ManifestSet(
        apps: [
            "com.browser": AppManifest(bundleID: "com.browser", body: .script(ScriptEngineTests.script)),
            "com.editor": AppManifest(bundleID: "com.editor", body: .scopes([ScopeEntry(level: "project", from: .title, kind: .title, match: #"^(.+?) - "#)])),
        ],
        sites: [:]
    )

    static func reading(_ bundleID: String, title: String? = nil) -> FrontReading {
        FrontReading(app: .bundleID(bundleID), trusted: true, document: nil, url: nil, title: title)
    }

    /// The chain of the browser when its script returned a page.
    static func pageChain(_ address: String) -> ContextChain {
        ChainBuilder.chain(
            for: ScriptEngineTests.reading("com.browser"),
            manifests: ScriptEngineTests.manifests,
            script: [ScriptEntry(level: "page", kind: .url, value: address)]
        )
    }

    static func page(_ address: String) -> String {
        #"[{"level": "page", "url": "\#(address)"}]"#
    }

    /// Makes a started engine with a subscriber, over a fake source and a fake runner, and waits until the engine read the source.
    static func started() async -> (ContextEngine, FakeFrontAppSource, FakeScriptRunner, AsyncStream<ContextChain>.AsyncIterator) {
        let source = FakeFrontAppSource()
        var reads = source.reads.makeAsyncIterator()
        let runner = FakeScriptRunner()
        let engine = ContextEngine(source: source, loadManifests: { ScriptEngineTests.manifests }, runner: runner)
        let (_, stream) = await engine.watch()
        await engine.start()
        await reads.next()
        return (engine, source, runner, stream.makeAsyncIterator())
    }

    @Test("A script result becomes the chain, with the site scope above the page")
    func scriptChain() async {
        // given a browser in front, and its script running
        var (engine, source, runner, chains) = await ScriptEngineTests.started()
        var starts = runner.starts.makeAsyncIterator()
        source.send(ScriptEngineTests.reading("com.browser"))
        #expect(await starts.next() == ScriptEngineTests.script)

        // when the script returns a page
        runner.finish(ScriptEngineTests.page("https://example.com/a"))
        let first = await chains.next()
        await engine.stop()

        // then the chain holds the app, the site and the page
        #expect(first == ScriptEngineTests.pageChain("https://example.com/a"))
        #expect(first?.scopes.map(\.level) == ["app", "site", "page"])
    }

    @Test("Manifests load at start, so a reading before the start gets the default")
    func loadsAtStart() async {
        // given an engine that has not started
        let source = FakeFrontAppSource()
        let engine = ContextEngine(source: source, loadManifests: { ScriptEngineTests.manifests })
        let reading = ScriptEngineTests.reading("com.editor", title: "Notes - Editor")

        // when it receives a reading, starts, and receives the reading again
        await engine.receive(reading)
        let before = await engine.currentChain()
        await engine.start()
        await engine.receive(reading)
        let after = await engine.currentChain()
        await engine.stop()

        // then only the second reading used the manifest
        #expect(before?.scopes.map(\.level) == ["app", "document"])
        #expect(after?.scopes.map(\.level) == ["app", "project"])
    }

    @Test(
        "A script that fails gives the default chain",
        arguments: [
            ScriptError.timeout as any Error,
            ScriptError.failed(status: 1, message: "syntax error") as any Error,
        ]
    )
    func scriptFails(error: any Error) async {
        var (engine, source, runner, chains) = await ScriptEngineTests.started()
        var starts = runner.starts.makeAsyncIterator()
        source.send(ScriptEngineTests.reading("com.browser", title: "T"))
        _ = await starts.next()

        runner.fail(error)
        let first = await chains.next()
        await engine.stop()

        #expect(first == ChainBuilder.chain(for: ScriptEngineTests.reading("com.browser", title: "T")))
    }

    @Test("A script that prints something that is not entries gives the default chain")
    func scriptOutputInvalid() async {
        var (engine, source, runner, chains) = await ScriptEngineTests.started()
        var starts = runner.starts.makeAsyncIterator()
        source.send(ScriptEngineTests.reading("com.browser", title: "T"))
        _ = await starts.next()

        runner.finish("hello")
        let first = await chains.next()
        await engine.stop()

        #expect(first == ChainBuilder.chain(for: ScriptEngineTests.reading("com.browser", title: "T")))
    }

    @Test("A script result that arrives after the front app changed is dropped")
    func lateResultDropped() async {
        // given a browser script that runs, and then a plain app in front
        var (engine, source, runner, chains) = await ScriptEngineTests.started()
        var starts = runner.starts.makeAsyncIterator()
        source.send(ScriptEngineTests.reading("com.browser"))
        _ = await starts.next()
        source.send(ScriptEngineTests.reading("com.plain"))
        let plain = await chains.next()

        // when the script of the browser returns late
        runner.finish(ScriptEngineTests.page("https://example.com/a"))
        await Wait.window(100)

        // then the plain app's chain stays
        #expect(plain == ChainBuilder.chain(for: ScriptEngineTests.reading("com.plain")))
        #expect(await engine.currentChain() == plain)
        await engine.stop()
    }

    @Test("A script result that arrives after stop changes no chain", arguments: 0..<50)
    func resultAfterStopDropped(run: Int) async {
        // given a browser script that runs
        let (engine, source, runner, _) = await ScriptEngineTests.started()
        var starts = runner.starts.makeAsyncIterator()
        source.send(ScriptEngineTests.reading("com.browser"))
        _ = await starts.next()

        // when the engine stops, and the script returns
        await engine.stop()
        runner.finish(ScriptEngineTests.page("https://example.com/a"))
        await Wait.window(100)

        // then the engine has no chain
        #expect(await engine.currentChain() == nil)
    }

    @Test("An older script result never replaces the result of a newer reading")
    func olderResultDropped() async {
        // given two readings of the browser, each with its own script run
        var (engine, source, runner, chains) = await ScriptEngineTests.started()
        var starts = runner.starts.makeAsyncIterator()
        source.send(ScriptEngineTests.reading("com.browser", title: "one"))
        _ = await starts.next()
        source.send(ScriptEngineTests.reading("com.browser", title: "two"))
        _ = await starts.next()

        // when the older run returns first, and then the newer run
        runner.finish(ScriptEngineTests.page("https://example.com/old"))
        runner.finish(ScriptEngineTests.page("https://example.com/new"))
        let first = await chains.next()
        await Wait.window(100)

        // then the first chain is the newer result, and it stays
        #expect(first == ScriptEngineTests.pageChain("https://example.com/new"))
        #expect(await engine.currentChain() == first)
        await engine.stop()
    }
}

// MARK: - The process runner

@Suite("Process script runner", .timeLimit(.minutes(1)))
struct ProcessScriptRunnerTests {
    /// Writes one script into a fresh folder, and the caller removes the folder.
    static func script(_ text: String) throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appending(path: "ghostnote-scripts-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = folder.appending(path: "run.js")
        try Data(text.utf8).write(to: file)
        return file
    }

    @Test("A script's output reaches the engine's parser")
    func output() async throws {
        let file = try ProcessScriptRunnerTests.script(#"JSON.stringify([{level: "page", url: "https://example.com/a"}]);"#)
        defer { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }

        let data = try await ProcessScriptRunner().output(of: file)

        #expect(try ScriptEntry.parse(data) == [ScriptEntry(level: "page", kind: .url, value: "https://example.com/a")])
    }

    @Test("A script that runs past the limit is ended")
    func timeout() async throws {
        let file = try ProcessScriptRunnerTests.script("delay(30);")
        defer { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }

        await #expect(throws: ScriptError.timeout) {
            try await ProcessScriptRunner(limit: .milliseconds(300)).output(of: file)
        }
    }

    @Test("A script with an error gives a failure with its message")
    func failure() async throws {
        let file = try ProcessScriptRunnerTests.script("this is not javascript(")
        defer { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }

        do {
            _ = try await ProcessScriptRunner().output(of: file)
            Issue.record("The broken script gave output.")
        } catch ScriptError.failed(let status, let message) {
            #expect(status != 0)
            #expect(message.isEmpty == false)
        } catch {
            Issue.record("The broken script threw \(error).")
        }
    }

    @Test("A cancelled run ends with a cancellation and not a timeout")
    func cancelled() async throws {
        let file = try ProcessScriptRunnerTests.script("delay(30);")
        defer { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }

        let run = Task {
            try await ProcessScriptRunner().output(of: file)
        }
        run.cancel()

        await #expect(throws: CancellationError.self) {
            try await run.value
        }
    }
}
