import Foundation

/// The Markdown styler finds the spans of a note's source that the editor shows styled.
/// It is a pure function of the text, so a test covers it with no UI, and an unclosed marker gives no span.
enum MarkdownStyler {
    private static let heading = MarkdownStyler.regex(#"^(#{1,6})[ \t]+\S.*$"#, options: .anchorsMatchLines)
    private static let bold = MarkdownStyler.regex(#"(\*\*|__)(?=\S)(.+?)(?<=\S)\1"#)
    private static let italic = MarkdownStyler.regex(#"(?<![*_\w])([*_])(?![*_\s])(.+?)(?<![*_\s])\1(?![*_\w])"#)
    private static let checkbox = MarkdownStyler.regex(#"^[ \t]*[-*+][ \t]+(\[[ xX]\])"#, options: .anchorsMatchLines)

    /// Returns the spans in the order heading, bold, italic, checkbox, which is the order the editor applies them in.
    static func spans(in text: String) -> [MarkdownSpan] {
        let whole = NSRange(text.startIndex..., in: text)
        let source = text as NSString
        var spans: [MarkdownSpan] = []

        for match in MarkdownStyler.heading.matches(in: text, range: whole) {
            let level = match.range(at: 1).length
            spans.append(MarkdownSpan(kind: .heading(level: level), range: match.range))
        }
        for match in MarkdownStyler.bold.matches(in: text, range: whole) {
            spans.append(MarkdownSpan(kind: .bold, range: match.range))
        }
        for match in MarkdownStyler.italic.matches(in: text, range: whole) {
            spans.append(MarkdownSpan(kind: .italic, range: match.range))
        }
        for match in MarkdownStyler.checkbox.matches(in: text, range: whole) {
            let marker = match.range(at: 1)
            let checked = source.substring(with: marker) != "[ ]"
            spans.append(MarkdownSpan(kind: .checkbox(checked: checked), range: marker))
        }
        return spans
    }

    private static func regex(_ pattern: String, options: NSRegularExpression.Options = []) -> NSRegularExpression {
        do {
            return try NSRegularExpression(pattern: pattern, options: options)
        } catch {
            preconditionFailure("The Markdown pattern \(pattern) is not a valid regular expression: \(error)")
        }
    }
}
