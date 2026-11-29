import Foundation

/// The context engine watches the front app and publishes each new context chain to every subscriber (G-05, G-15).
/// One actor owns the current chain and the subscriber map, so no subscriber sees a chain out of order.
/// It publishes a chain only when the chain differs from the one it published last (G-12).
/// It loads the app and site manifests at `start()`, and runs the script of a script manifest off the actor (R-004-02).
public actor ContextEngine {
    private let source: any FrontAppSource
    private let loadManifests: @Sendable () -> ManifestSet
    private let runner: any ScriptRunner
    private var manifests = ManifestSet.empty
    private var watchers: [UUID: AsyncStream<ContextChain>.Continuation] = [:]
    private var current: ContextChain?
    private var task: Task<Void, Never>?
    private var script: Task<Void, Never>?
    private var generation = 0

    init(
        source: any FrontAppSource,
        loadManifests: @escaping @Sendable () -> ManifestSet = { ManifestSet.empty },
        runner: any ScriptRunner = ProcessScriptRunner()
    ) {
        self.source = source
        self.loadManifests = loadManifests
        self.runner = runner
    }

    /// Starts the watch, and a second call while the watch runs does nothing.
    /// A start after `stop()` reads the source again, and loads the manifests again.
    public func start() {
        guard self.task == nil else { return }
        self.manifests = self.loadManifests()
        self.task = Task {
            for await reading in await self.source.readings() {
                // A reading that reached the task before stop() and waited for the actor belongs to an ended read (R-002-09).
                guard Task.isCancelled == false else { break }
                self.receive(reading)
            }
        }
    }

    /// Stops the watch and finishes every open subscriber stream.
    /// The current chain stays, so a later `watch()` still starts with it.
    /// A script that still runs is ended, and its result changes nothing after `stop()` returns.
    public func stop() {
        self.task?.cancel()
        self.task = nil
        self.supersedeScript()
        for watcher in self.watchers.values {
            watcher.finish()
        }
        self.watchers = [:]
    }

    /// Returns the chain the engine published last, or nil before the first reading.
    public func currentChain() -> ContextChain? {
        self.current
    }

    /// Publishes the chain of a reading at once, or the app scope at once and the full chain after the script of the app's manifest ran.
    /// Each reading supersedes the script of the one before, so a result for an older reading never replaces a newer chain.
    func receive(_ reading: FrontReading) {
        self.supersedeScript()

        guard case .bundleID(let bundleID) = reading.app, case .script(let file)? = self.manifests.apps[bundleID]?.body else {
            self.publish(ChainBuilder.chain(for: reading, manifests: self.manifests))
            return
        }

        // The engine never keeps the previous app's chain (R-002-13), and the same app keeps its last chain so rows do not flash.
        let appScope = ChainBuilder.appScope(for: reading)
        if self.current?.scopes.first != appScope {
            self.publish(ContextChain(scopes: [appScope]))
        }

        let generation = self.generation
        let runner = self.runner
        self.script = Task {
            let entries = await ScriptEntry.run(file, using: runner)
            self.finishScript(for: reading, entries: entries, generation: generation)
        }
    }

    /// Ends the running script, and counts a generation so a result that is already on its way back finds that it is stale.
    private func supersedeScript() {
        self.script?.cancel()
        self.script = nil
        self.generation += 1
    }

    private func finishScript(for reading: FrontReading, entries: [ScriptEntry]?, generation: Int) {
        guard generation == self.generation else { return } // A newer reading or a stop came first, so this result is stale.
        self.script = nil
        self.publish(ChainBuilder.chain(for: reading, manifests: self.manifests, script: entries))
    }

    private func publish(_ next: ContextChain) {
        guard next != self.current else { return }

        self.current = next
        for watcher in self.watchers.values {
            watcher.yield(next)
        }
    }
}

// MARK: - Subscribers

extension ContextEngine {
    /// Returns a stream of every chain after the call, which starts with the current chain when one exists.
    /// Each call gets its own stream, which ends at `unwatch(_:)`, at `stop()`, or when its reader ends (R-002-08).
    public func watch() -> (UUID, AsyncStream<ContextChain>) {
        let id = UUID()
        let (stream, continuation) = AsyncStream<ContextChain>.makeStream()
        continuation.onTermination = { _ in
            Task { await self.unwatch(id) }
        }
        if let current = self.current {
            continuation.yield(current)
        }
        self.watchers[id] = continuation
        return (id, stream)
    }

    public func unwatch(_ id: UUID) {
        self.watchers[id]?.finish()
        self.watchers[id] = nil
    }

    /// Returns the number of open subscriber streams, for the tests.
    func watcherCount() -> Int {
        self.watchers.count
    }
}
