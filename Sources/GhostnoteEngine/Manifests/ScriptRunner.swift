import Foundation
import os
import Synchronization

/// A script runner runs one strategy script and returns what the script printed (R-004-01).
/// The engine reads scripts only through this protocol, so a test drives the engine with no `osascript` and no browser.
protocol ScriptRunner: Sendable {
    /// Returns the standard output of the script, and throws when the script fails, runs past its limit, or the caller's task is cancelled.
    func output(of script: URL) async throws -> Data
}

/// Why a script gave no output.
enum ScriptError: Error, Sendable, Hashable, CustomStringConvertible {
    case timeout
    case failed(status: Int32, message: String)

    var description: String {
        switch self {
        case .timeout:
            "The script ran past its limit and was ended."

        case .failed(let status, let message):
            "The script exited with status \(status): \(message)"
        }
    }
}

/// The process runner runs a script with `/usr/bin/osascript -l JavaScript` off the main thread, and ends the process at the limit (R-004-01).
/// A cancelled task ends the process too, so a newer reading never waits for the script of an older one.
struct ProcessScriptRunner: ScriptRunner {
    /// The limit of one script run, after which the process is ended and the default chain applies.
    static let limit: Duration = .seconds(2)

    var limit: Duration = ProcessScriptRunner.limit

    func output(of script: URL) async throws -> Data {
        let job = ScriptJob(script: script, limit: self.limit)
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                // The pipes read until the process ends, so the wait stays on a dispatch thread and never on the cooperative pool.
                DispatchQueue.global().async {
                    continuation.resume(with: Result { try job.run() })
                }
            }
        } onCancel: {
            job.cancel()
        }
    }
}

// MARK: - One run

/// One run of one script, which `run()` blocks on and `cancel()` and the limit end from other threads.
/// Process is not Sendable, so every touch of it happens under the one lock.
private final class ScriptJob: @unchecked Sendable {
    private struct State {
        var running = false
        var finished = false
        var cancelled = false
        var timedOut = false
    }

    private let process = Process()
    private let script: URL
    private let limit: Duration
    private let state = Mutex(State())

    init(script: URL, limit: Duration) {
        self.script = script
        self.limit = limit
    }

    func run() throws -> Data {
        let output = Pipe()
        let errors = Pipe()
        self.process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        self.process.arguments = ["-l", "JavaScript", self.script.path]
        self.process.standardOutput = output
        self.process.standardError = errors

        try self.state.withLock { state in
            // A cancel that came before the launch must not start the process at all.
            guard state.cancelled == false else { throw CancellationError() }
            try self.process.run()
            state.running = true
        }
        let parts = self.limit.components
        let seconds = Double(parts.seconds) + Double(parts.attoseconds) / 1e18
        DispatchQueue.global().asyncAfter(deadline: .now() + seconds) {
            self.expire()
        }

        let message = Mutex(Data())
        let group = DispatchGroup()
        group.enter()
        DispatchQueue.global().async {
            message.withLock { $0 = errors.fileHandleForReading.readDataToEndOfFile() }
            group.leave()
        }
        let data = output.fileHandleForReading.readDataToEndOfFile()
        group.wait()
        self.process.waitUntilExit()

        let (cancelled, timedOut) = self.state.withLock { state in
            state.finished = true
            return (state.cancelled, state.timedOut)
        }
        if cancelled { throw CancellationError() }
        if timedOut { throw ScriptError.timeout }
        guard self.process.terminationStatus == 0 else {
            let text = String(decoding: message.withLock { $0 }, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
            throw ScriptError.failed(status: self.process.terminationStatus, message: text)
        }
        return data
    }

    func cancel() {
        self.state.withLock { state in
            state.cancelled = true
            self.end(state)
        }
    }

    private func expire() {
        self.state.withLock { state in
            // A script that finished first must not read as a timeout.
            guard state.running, state.finished == false else { return }
            state.timedOut = true
            self.process.terminate()
        }
    }

    /// Ends the process when it runs, and never touches it before the launch or after it finished, where terminate would raise.
    private func end(_ state: State) {
        guard state.running, state.finished == false else { return }
        self.process.terminate()
    }
}

// MARK: - Running for the engine

extension ScriptEntry {
    private static let logger = Logger(subsystem: "ghostnote", category: "manifests")

    /// Runs a script and parses its entries, and gives nil with the cause in the log when anything fails, so the default chain applies (R-004-02).
    /// A cancelled run gives nil with no log, because a newer reading ended it and nothing failed.
    static func run(_ script: URL, using runner: any ScriptRunner) async -> [ScriptEntry]? {
        do {
            return try ScriptEntry.parse(try await runner.output(of: script))
        } catch is CancellationError {
            return nil
        } catch {
            ScriptEntry.logger.error("The script \(script.path, privacy: .public) gave no scopes: \(String(describing: error), privacy: .public)")
            return nil
        }
    }
}
