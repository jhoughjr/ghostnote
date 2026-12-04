import Carbon.HIToolbox
import os

/// The hotkey center registers one global hotkey through Carbon, with no package dependency, and calls back on the main actor.
/// Carbon needs no Accessibility permission for a hotkey, and a combo that another app holds fails to register.
@MainActor
final class HotKeyCenter {
    private static let logger = Logger(subsystem: "ghostnote", category: "hotkey")

    /// The four-character code `GHNT` that marks the app's hotkey.
    private static let signature: OSType = 0x4748_4E54

    private let onPress: () -> Void
    private var hotKey: EventHotKeyRef?
    private var handler: EventHandlerRef?

    init(onPress: @escaping () -> Void) {
        self.onPress = onPress
    }

    /// Replaces the registered hotkey, and returns false when the system refuses the combo.
    @discardableResult
    func register(_ combo: HotKeyCombo) -> Bool {
        self.unregister()
        self.installHandler()

        let id = EventHotKeyID(signature: HotKeyCenter.signature, id: 1)
        let status = RegisterEventHotKey(combo.keyCode, combo.modifiers, id, GetApplicationEventTarget(), 0, &self.hotKey)
        guard status == noErr else {
            HotKeyCenter.logger.error("The hotkey \(combo.display, privacy: .public) was refused with status \(status)")
            self.hotKey = nil
            return false
        }

        return true
    }

    func unregister() {
        if let hotKey = self.hotKey {
            UnregisterEventHotKey(hotKey)
            self.hotKey = nil
        }
    }

    fileprivate func fire() {
        self.onPress()
    }

    private func installHandler() {
        guard self.handler == nil else { return }

        var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let userData = Unmanaged.passUnretained(self).toOpaque()
        let status = InstallEventHandler(
            GetApplicationEventTarget(),
            { _, _, userData in
                guard let userData else { return noErr }

                // Carbon delivers application events on the main thread.
                let center = Unmanaged<HotKeyCenter>.fromOpaque(userData).takeUnretainedValue()
                MainActor.assumeIsolated {
                    center.fire()
                }
                return noErr
            },
            1,
            &eventType,
            userData,
            &self.handler
        )
        if status != noErr {
            HotKeyCenter.logger.error("The hotkey handler was refused with status \(status)")
        }
    }
}
