import AppKit

/// The app delegate owns the settings, the note library, the panel, the hotkey and the menu bar item for the life of the app.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let settings = AppSettings()
    private lazy var library = NoteLibrary(settings: self.settings)
    private lazy var controller = PanelController(library: self.library)
    private lazy var settingsWindow = SettingsWindowController(settings: self.settings)
    private lazy var hotKey = HotKeyCenter { [weak self] in
        self?.controller.togglePanel()
    }
    private var menu: StatusMenu?

    func applicationDidFinishLaunching(_ notification: Notification) {
        self.settings.onChange = { [weak self] in
            self?.library.reload()
            self?.controller.libraryChanged()
        }
        self.settings.onHotKeyChange = { [weak self] in
            self?.registerHotKey(alert: true)
        }

        let menu = StatusMenu(controller: self.controller, library: self.library) { [weak self] in
            self?.settingsWindow.show()
        }
        self.controller.onMarkChange = { [weak menu] hasNote in
            menu?.setMark(hasNote)
        }
        self.menu = menu

        self.registerHotKey(alert: false)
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

    /// A refused combo, which another app holds, only alerts when the user just picked it.
    private func registerHotKey(alert: Bool) {
        let combo = self.settings.hotKey
        guard self.hotKey.register(combo) == false else { return }
        guard alert else { return }

        let message = NSAlert()
        message.messageText = "The shortcut \(combo.display) is taken"
        message.informativeText = "Another app holds it. Pick a different shortcut in Settings."
        message.runModal()
    }
}
