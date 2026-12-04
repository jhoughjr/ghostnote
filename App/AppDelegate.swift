import AppKit

/// The app delegate owns the settings and the menu bar item for the life of the app.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let settings = AppSettings()
    private var menu: StatusMenu?

    func applicationDidFinishLaunching(_ notification: Notification) {
        self.menu = StatusMenu()
    }
}
