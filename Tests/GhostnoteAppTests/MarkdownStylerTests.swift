import Foundation
import Testing

@Suite("Markdown styler", .timeLimit(.minutes(1)))
struct MarkdownStylerTests {
    private func kinds(_ text: String) -> [MarkdownSpan.Kind] {
        MarkdownStyler.spans(in: text).map(\.kind)
    }

    private func slices(_ text: String) -> [String] {
        let source = text as NSString
        return MarkdownStyler.spans(in: text).map { source.substring(with: $0.range) }
    }

    @Test("A heading gets its level and spans the whole line")
    func heading() {
        let text = "# Title\n### Third\nplain"

        #expect(self.kinds(text) == [.heading(level: 1), .heading(level: 3)])
        #expect(self.slices(text) == ["# Title", "### Third"])
    }

    @Test("Seven hashes are not a heading")
    func sevenHashes() {
        #expect(self.kinds("####### too deep").isEmpty)
    }

    @Test("Bold and italic span their markers")
    func boldAndItalic() {
        let text = "a **bold** and *italic* and __also__ and _this_"

        #expect(self.kinds(text) == [.bold, .bold, .italic, .italic])
        #expect(self.slices(text) == ["**bold**", "__also__", "*italic*", "_this_"])
    }

    @Test("An unclosed marker and a snake_case word give no span")
    func unclosed() {
        #expect(self.kinds("a **never closed and snake_case_name").isEmpty)
    }

    @Test("A checkbox span is the three characters of the box, and it knows when it is checked")
    func checkbox() {
        let text = "- [ ] open\n- [x] done\n* [X] also done"

        #expect(self.kinds(text) == [.checkbox(checked: false), .checkbox(checked: true), .checkbox(checked: true)])
        #expect(self.slices(text) == ["[ ]", "[x]", "[X]"])
    }

    @Test("A box that is not on a list line is plain text")
    func checkboxInProse() {
        #expect(self.kinds("see [ ] here").isEmpty)
    }

    @Test("Styling reads the text and never changes it")
    func textUnchanged() {
        let text = "# H\n**b** *i*\n- [ ] t"

        _ = MarkdownStyler.spans(in: text)

        #expect(text == "# H\n**b** *i*\n- [ ] t")
    }
}
