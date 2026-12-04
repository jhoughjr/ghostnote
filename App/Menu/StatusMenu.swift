import AppKit

/// The status menu is the menu bar item of the app.
/// It shows or hides the panel, opens the notes folder in Finder and the settings, and quits.
/// A dot beside the icon marks a current context that has a note.
@MainActor
final class StatusMenu: NSObject, NSMenuDelegate {
    private let controller: PanelController
    private let library: NoteLibrary
    private let openSettings: () -> Void
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let panelItem = NSMenuItem(title: "", action: #selector(StatusMenu.togglePanel), keyEquivalent: "")

    init(controller: PanelController, library: NoteLibrary, openSettings: @escaping () -> Void) {
        self.controller = controller
        self.library = library
        self.openSettings = openSettings
        super.init()

        self.item.button?.image = NSImage(systemSymbolName: "note.text", accessibilityDescription: "Ghostnote")
        let folderItem = NSMenuItem(title: "Open Notes Folder", action: #selector(StatusMenu.openFolder), keyEquivalent: "")
        let settingsItem = NSMenuItem(title: "Settings…", action: #selector(StatusMenu.settings), keyEquivalent: ",")
        let quitItem = NSMenuItem(title: "Quit Ghostnote", action: #selector(StatusMenu.quit), keyEquivalent: "q")
        let menu = NSMenu()
        menu.delegate = self
        for entry in [self.panelItem, folderItem, settingsItem, quitItem] {
            entry.target = self
            menu.addItem(entry)
        }
        self.item.menu = menu
    }

    /// Shows or clears the dot that marks a context with a note.
    func setMark(_ hasNote: Bool) {
        self.item.button?.title = hasNote ? " •" : ""
        self.item.button?.imagePosition = hasNote ? .imageLeading : .imageOnly
        self.item.button?.setAccessibilityLabel(hasNote ? "Ghostnote, this context has a note" : "Ghostnote")
    }

    // MARK: - NSMenuDelegate

    /// Sets the title each time the menu opens, so it follows the panel at that moment.
    func menuNeedsUpdate(_ menu: NSMenu) {
        self.panelItem.title = self.controller.isPanelVisible ? "Hide Panel" : "Show Panel"
    }

    // MARK: - Actions

    @objc private func togglePanel() {
        self.controller.togglePanel()
    }

    @objc private func openFolder() {
        self.library.openInFinder()
    }

    @objc private func settings() {
        self.openSettings()
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}
