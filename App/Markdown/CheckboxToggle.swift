import Foundation

/// A checkbox toggle is the one-character edit that flips a `- [ ]` box, found from a click position in the note's source.
/// Only the character between the brackets changes, so the rest of the text on disk stays as typed.
struct CheckboxToggle: Equatable {
    /// The range of the character between the brackets.
    let range: NSRange

    /// A space for a box that was checked, and `x` for one that was not.
    let replacement: String

    /// Finds the box under an insertion index, where the three characters of `[ ]` and the boundary after them all count as a hit.
    init?(in text: String, at index: Int) {
        for span in MarkdownStyler.spans(in: text) {
            guard case .checkbox(let checked) = span.kind else { continue }
            guard index >= span.range.location, index <= span.range.location + span.range.length else { continue }

            self.range = NSRange(location: span.range.location + 1, length: 1)
            self.replacement = checked ? " " : "x"
            return
        }
        return nil
    }

    /// Returns the text with the box flipped.
    func applied(to text: String) -> String {
        (text as NSString).replacingCharacters(in: self.range, with: self.replacement)
    }
}
