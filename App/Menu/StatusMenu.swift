import AppKit

/// The status menu is the menu bar item of the app.
/// It holds the items that the app adds one step at a time, and Quit.
@MainActor
final class StatusMenu: NSObject {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

    override init() {
        super.init()

        self.item.button?.image = NSImage(systemSymbolName: "note.text", accessibilityDescription: "Ghostnote")
        let quitItem = NSMenuItem(title: "Quit Ghostnote", action: #selector(StatusMenu.quit), keyEquivalent: "q")
        quitItem.target = self
        let menu = NSMenu()
        menu.addItem(quitItem)
        self.item.menu = menu
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}
