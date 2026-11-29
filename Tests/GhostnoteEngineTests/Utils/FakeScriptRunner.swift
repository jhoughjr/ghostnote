import Foundation
import Synchronization
@testable import GhostnoteEngine

/// A test drives this script runner by hand, in place of `osascript`.
/// Each run signals its start on `starts` and then waits, and the test ends the oldest waiting run with `finish(_:)` or `fail(_:)`.
/// A cancelled run keeps waiting until the test ends it, so a test can send a result that arrives after the engine moved on (A-1).
final class FakeScriptRunner: ScriptRunner {
    let starts: AsyncStream<URL>
    private let startSignal: AsyncStream<URL>.Continuation
    private let waiting = Mutex<[CheckedContinuation<Data, any Error>]>([])

    init() {
        (self.starts, self.startSignal) = AsyncStream<URL>.makeStream()
    }

    func output(of script: URL) async throws -> Data {
        try await withCheckedThrowingContinuation { continuation in
            self.waiting.withLock { $0.append(continuation) }
            self.startSignal.yield(script)
        }
    }

    /// Ends the oldest waiting run with the given output.
    func finish(_ text: String) {
        self.waiting.withLock { $0.removeFirst() }.resume(returning: Data(text.utf8))
    }

    /// Ends the oldest waiting run with an error.
    func fail(_ error: any Error) {
        self.waiting.withLock { $0.removeFirst() }.resume(throwing: error)
    }
}
