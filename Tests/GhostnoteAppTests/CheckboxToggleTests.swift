import Testing

@Suite("Checkbox toggle", .timeLimit(.minutes(1)))
struct CheckboxToggleTests {
    @Test("A click on an open box checks it and changes only that character")
    func check() throws {
        let text = "intro\n- [ ] buy milk\n- [ ] call"

        let toggle = try #require(CheckboxToggle(in: text, at: 9))

        #expect(toggle.applied(to: text) == "intro\n- [x] buy milk\n- [ ] call")
    }

    @Test("A click on a checked box opens it")
    func uncheck() throws {
        let text = "- [x] done"

        let toggle = try #require(CheckboxToggle(in: text, at: 3))

        #expect(toggle.applied(to: text) == "- [ ] done")
    }

    @Test("A click on the text of the item is not a toggle")
    func textClick() {
        #expect(CheckboxToggle(in: "- [ ] buy milk", at: 9) == nil)
    }

    @Test("A click on a line with no box is not a toggle")
    func noBox() {
        #expect(CheckboxToggle(in: "just a line", at: 3) == nil)
    }

    @Test("The boundary after the closing bracket still counts as the box")
    func boundary() throws {
        let toggle = try #require(CheckboxToggle(in: "- [ ] a", at: 5))

        #expect(toggle.replacement == "x")
    }
}
