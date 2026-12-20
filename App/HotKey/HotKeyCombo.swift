import Carbon.HIToolbox

/// A hotkey combo is one key and its modifiers, in the numbers that Carbon's hotkey registration takes.
/// It is a pure value that saves as `keyCode:modifiers`, and it needs at least one of Command, Option or Control so a plain key is never taken from typing.
struct HotKeyCombo: Equatable {
    /// Option Command N, which the app registers until the user picks another.
    static let standard: HotKeyCombo = {
        guard let combo = HotKeyCombo(keyCode: UInt32(kVK_ANSI_N), modifiers: UInt32(optionKey | cmdKey)) else {
            preconditionFailure("The standard hotkey has no Command, Option or Control.")
        }
        return combo
    }()

    private static let required = UInt32(cmdKey | optionKey | controlKey)

    private static let letters: [Int: String] = [
        kVK_ANSI_A: "A", kVK_ANSI_B: "B", kVK_ANSI_C: "C", kVK_ANSI_D: "D", kVK_ANSI_E: "E", kVK_ANSI_F: "F", kVK_ANSI_G: "G",
        kVK_ANSI_H: "H", kVK_ANSI_I: "I", kVK_ANSI_J: "J", kVK_ANSI_K: "K", kVK_ANSI_L: "L", kVK_ANSI_M: "M", kVK_ANSI_N: "N",
        kVK_ANSI_O: "O", kVK_ANSI_P: "P", kVK_ANSI_Q: "Q", kVK_ANSI_R: "R", kVK_ANSI_S: "S", kVK_ANSI_T: "T", kVK_ANSI_U: "U",
        kVK_ANSI_V: "V", kVK_ANSI_W: "W", kVK_ANSI_X: "X", kVK_ANSI_Y: "Y", kVK_ANSI_Z: "Z",
        kVK_ANSI_0: "0", kVK_ANSI_1: "1", kVK_ANSI_2: "2", kVK_ANSI_3: "3", kVK_ANSI_4: "4",
        kVK_ANSI_5: "5", kVK_ANSI_6: "6", kVK_ANSI_7: "7", kVK_ANSI_8: "8", kVK_ANSI_9: "9",
        kVK_Space: "Space", kVK_Return: "Return", kVK_Tab: "Tab",
    ]

    let keyCode: UInt32
    let modifiers: UInt32

    /// The combo as the symbols a Mac menu shows, for example `⌃⌥⌘N`.
    var display: String {
        var text = ""
        if self.modifiers & UInt32(controlKey) != 0 { text += "⌃" }
        if self.modifiers & UInt32(optionKey) != 0 { text += "⌥" }
        if self.modifiers & UInt32(shiftKey) != 0 { text += "⇧" }
        if self.modifiers & UInt32(cmdKey) != 0 { text += "⌘" }
        return text + (HotKeyCombo.letters[Int(self.keyCode)] ?? "Key \(self.keyCode)")
    }

    var stored: String {
        "\(self.keyCode):\(self.modifiers)"
    }

    /// Returns nil when the combo has none of Command, Option or Control.
    init?(keyCode: UInt32, modifiers: UInt32) {
        guard modifiers & HotKeyCombo.required != 0 else { return nil }

        self.keyCode = keyCode
        self.modifiers = modifiers
    }

    /// Returns nil for text that is not `keyCode:modifiers` with a legal modifier set.
    init?(stored: String) {
        let parts = stored.split(separator: ":")
        guard parts.count == 2, let keyCode = UInt32(parts[0]), let modifiers = UInt32(parts[1]) else { return nil }

        self.init(keyCode: keyCode, modifiers: modifiers)
    }
}
