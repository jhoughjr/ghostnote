import AppKit

/// The status menu is the menu bar item that shows or hides the panel, stops or starts the engine, and quits.
/// One item switches its title between stop and start, so the menu follows the engine state.
@MainActor
final class StatusMenu: NSObject, NSMenuDelegate {
    private let controller: PanelController
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let panelItem = NSMenuItem(title: "", action: #selector(StatusMenu.togglePanel), keyEquivalent: "")
    private let engineItem = NSMenuItem(title: "", action: #selector(StatusMenu.toggleEngine), keyEquivalent: "")

    init(controller: PanelController) {
        self.controller = controller
        super.init()

        self.item.button?.title = "Ghostnote"
        let quitItem = NSMenuItem(title: "Quit", action: #selector(StatusMenu.quit), keyEquivalent: "q")
        let menu = NSMenu()
        menu.delegate = self
        for entry in [self.panelItem, self.engineItem, quitItem] {
            entry.target = self
            menu.addItem(entry)
        }
        self.item.menu = menu
    }

    // MARK: - NSMenuDelegate

    /// Sets the titles each time the menu opens, so they follow the state at that moment.
    func menuNeedsUpdate(_ menu: NSMenu) {
        self.panelItem.title = self.controller.isPanelVisible ? "Hide panel" : "Show panel"
        self.engineItem.title = self.controller.isRunning ? "Stop engine" : "Start engine"
    }

    @objc private func togglePanel() {
        if self.controller.isPanelVisible {
            self.controller.hidePanel()
        } else {
            self.controller.showPanel()
        }
    }

    @objc private func toggleEngine() {
        let controller = self.controller
        Task {
            if controller.isRunning {
                await controller.stop()
            } else {
                await controller.start()
            }
        }
    }

    @objc private func quit() {
        NSApplication.shared.terminate(nil)
    }
}
