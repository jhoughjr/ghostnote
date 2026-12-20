import AppKit

/// The hotkey recorder is a button that shows the current combo, and on a click waits for the next key press to take as the new combo.
/// Escape cancels, and a press with no Command, Option or Control is ignored until a legal one comes.
@MainActor
final class HotKeyRecorder {
    let view = NSButton()
    private var monitor: Any?
    private var combo: HotKeyCombo
    private let onChange: (HotKeyCombo) -> Void

    init(combo: HotKeyCombo, onChange: @escaping (HotKeyCombo) -> Void) {
        self.combo = combo
        self.onChange = onChange

        self.view.bezelStyle = .rounded
        self.view.target = self
        self.view.action = #selector(HotKeyRecorder.clicked)
        self.show()
    }

    private func show() {
        self.view.title = self.combo.display
    }

    @objc private func clicked() {
        guard self.monitor == nil else { return }

        self.view.title = "Press a shortcut"
        self.monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            MainActor.assumeIsolated {
                self.take(event)
            }
            return nil
        }
    }

    private func take(_ event: NSEvent) {
        if event.keyCode == 53 { // Escape
            self.finish()
            return
        }
        guard let combo = HotKeyCombo(event: event) else { return }

        self.combo = combo
        self.finish()
        self.onChange(combo)
    }

    private func finish() {
        if let monitor = self.monitor {
            NSEvent.removeMonitor(monitor)
        }
        self.monitor = nil
        self.show()
    }
}
