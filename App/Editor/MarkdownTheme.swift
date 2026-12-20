import AppKit

/// The Markdown theme turns the spans of a note into fonts and colors on its text storage.
/// It sets attributes only, and the characters stay as typed.
@MainActor
enum MarkdownTheme {
    static let baseFont = NSFont.systemFont(ofSize: 13)

    /// Larger headings by level, one through six.
    private static let headingSizes: [CGFloat] = [24, 20, 17, 15, 14, 13]

    static func apply(_ spans: [MarkdownSpan], to storage: NSTextStorage) {
        let whole = NSRange(location: 0, length: storage.length)
        storage.beginEditing()
        storage.setAttributes([.font: MarkdownTheme.baseFont, .foregroundColor: NSColor.labelColor], range: whole)
        for span in spans {
            switch span.kind {
            case .heading(let level):
                let size = MarkdownTheme.headingSizes[min(max(level, 1), 6) - 1]
                storage.addAttribute(.font, value: NSFont.systemFont(ofSize: size, weight: .bold), range: span.range)

            case .bold:
                MarkdownTheme.convert(storage, range: span.range, toHave: .boldFontMask)

            case .italic:
                MarkdownTheme.convert(storage, range: span.range, toHave: .italicFontMask)

            case .checkbox(let checked):
                let color: NSColor = checked ? .secondaryLabelColor : .controlAccentColor
                storage.addAttributes([.foregroundColor: color, .font: NSFont.monospacedSystemFont(ofSize: 13, weight: .medium)], range: span.range)
            }
        }
        storage.endEditing()
    }

    /// Adds a trait to each font run in the range, so bold inside a heading keeps the heading size.
    private static func convert(_ storage: NSTextStorage, range: NSRange, toHave trait: NSFontTraitMask) {
        storage.enumerateAttribute(.font, in: range) { value, run, _ in
            guard let font = value as? NSFont else { return }

            storage.addAttribute(.font, value: NSFontManager.shared.convert(font, toHaveTrait: trait), range: run)
        }
    }
}
