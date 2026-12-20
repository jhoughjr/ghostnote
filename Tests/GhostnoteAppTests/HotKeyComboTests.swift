import Carbon.HIToolbox
import Testing

@Suite("Hotkey combo", .timeLimit(.minutes(1)))
struct HotKeyComboTests {
    @Test("The standard combo is Option Command N")
    func standard() {
        #expect(HotKeyCombo.standard.display == "⌥⌘N")
    }

    @Test("A combo with no Command, Option or Control is refused")
    func needsModifier() {
        #expect(HotKeyCombo(keyCode: UInt32(kVK_ANSI_N), modifiers: UInt32(shiftKey)) == nil)
        #expect(HotKeyCombo(keyCode: UInt32(kVK_ANSI_N), modifiers: 0) == nil)
    }

    @Test("A combo saves and reads back as the same combo")
    func roundTrip() throws {
        let combo = try #require(HotKeyCombo(keyCode: UInt32(kVK_ANSI_J), modifiers: UInt32(controlKey | shiftKey | cmdKey)))

        #expect(HotKeyCombo(stored: combo.stored) == combo)
        #expect(combo.display == "⌃⇧⌘J")
    }

    @Test("Stored text that is not a combo reads as nil")
    func badStored() {
        #expect(HotKeyCombo(stored: "nonsense") == nil)
        #expect(HotKeyCombo(stored: "45:0") == nil)
    }
}
