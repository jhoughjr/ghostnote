import Foundation

/// The launch environment tells whether a check moved the app's folders to a temporary one.
/// With `GHOSTNOTE_HOME` set, the app writes nowhere else, and it keeps its settings in memory.
struct LaunchEnvironment {
    static let homeKey = "GHOSTNOTE_HOME"

    let home: URL?

    init(_ environment: [String: String] = ProcessInfo.processInfo.environment) {
        if let path = environment[LaunchEnvironment.homeKey], path.isEmpty == false {
            self.home = URL(fileURLWithPath: path, isDirectory: true)
        } else {
            self.home = nil
        }
    }
}
