import AppKit

/// The editor text view edits plain Markdown source, toggles a `- [ ]` box on a click, and shows a hint while it is empty.
/// A toggle goes through the text view's own change path, so undo works and the note saves like any typing.
final class EditorTextView: NSTextView {
    var placeholder = ""

    init() {
        super.init(frame: .zero)

        self.isRichText = false
        self.allowsUndo = true
        self.isAutomaticQuoteSubstitutionEnabled = false
        self.isAutomaticDashSubstitutionEnabled = false
        self.isAutomaticTextReplacementEnabled = false
        self.textContainerInset = NSSize(width: 4, height: 6)
        self.font = MarkdownTheme.baseFont
        self.isVerticallyResizable = true
        self.autoresizingMask = [.width]
        self.minSize = NSSize(width: 0, height: 0)
        self.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        self.textContainer?.widthTracksTextView = true
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
    }

    override func mouseDown(with event: NSEvent) {
        let point = self.convert(event.locationInWindow, from: nil)
        let index = self.characterIndexForInsertion(at: point)
        guard let toggle = CheckboxToggle(in: self.string, at: index) else {
            super.mouseDown(with: event)
            return
        }

        guard self.shouldChangeText(in: toggle.range, replacementString: toggle.replacement) else { return }

        self.textStorage?.replaceCharacters(in: toggle.range, with: toggle.replacement)
        self.didChangeText()
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)

        guard self.string.isEmpty, self.placeholder.isEmpty == false else { return }

        let origin = NSPoint(x: self.textContainerInset.width + (self.textContainer?.lineFragmentPadding ?? 0), y: self.textContainerInset.height)
        NSAttributedString(
            string: self.placeholder,
            attributes: [.font: MarkdownTheme.baseFont, .foregroundColor: NSColor.placeholderTextColor]
        ).draw(at: origin)
    }
}
