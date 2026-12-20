import AppKit
import Carbon.HIToolbox

// MARK: - From a key event

extension HotKeyCombo {
    /// Makes a combo from the key event that the recorder saw, and gives nil when no Command, Option or Control is held.
    init?(event: NSEvent) {
        let flags = event.modifierFlags
        var modifiers: UInt32 = 0
        if flags.contains(.command) { modifiers |= UInt32(cmdKey) }
        if flags.contains(.option) { modifiers |= UInt32(optionKey) }
        if flags.contains(.control) { modifiers |= UInt32(controlKey) }
        if flags.contains(.shift) { modifiers |= UInt32(shiftKey) }

        self.init(keyCode: UInt32(event.keyCode), modifiers: modifiers)
    }
}
