import AppKit

/// The app delegate owns the settings, the note library, the panel and the menu bar item for the life of the app.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let settings = AppSettings()
    private lazy var library = NoteLibrary(settings: self.settings)
    private lazy var controller = PanelController(library: self.library)
    private var menu: StatusMenu?

    func applicationDidFinishLaunching(_ notification: Notification) {
        self.settings.onChange = { [weak self] in
            self?.library.reload()
            self?.controller.libraryChanged()
        }
        self.menu = StatusMenu(controller: self.controller, library: self.library)
        Task {
            await self.controller.start()
        }
    }

    /// Saves typed text before the app ends, because a pause that has not run yet would lose it.
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        Task {
            await self.controller.flush()
            NSApp.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
    }
}
