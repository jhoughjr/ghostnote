import Foundation

/// A Markdown span is one piece of the source that the editor styles, with its range in UTF-16 units as NSTextStorage counts them.
/// The span styles the text and never changes it, so the text on disk is the text typed.
///
/// - heading: a line that starts with one to six `#` and a space, and the range is the whole line.
/// - bold: text between `**` or `__`, markers included.
/// - italic: text between `*` or `_`, markers included.
/// - checkbox: the three characters `[ ]` or `[x]` of a `- ` list line.
struct MarkdownSpan: Equatable {
    enum Kind: Equatable {
        case heading(level: Int)
        case bold
        case italic
        case checkbox(checked: Bool)
    }

    let kind: Kind
    let range: NSRange
}
