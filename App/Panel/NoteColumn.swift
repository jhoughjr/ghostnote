import AppKit
import GhostnoteStore

/// A note column shows the note of one folder kind for one scope, with a label when personal and team sit side by side.
@MainActor
final class NoteColumn {
    let view = NSStackView()

    init(kind: FolderKind, note: Note?, labelled: Bool) {
        self.view.orientation = .vertical
        self.view.alignment = .leading
        self.view.spacing = 2

        if labelled {
            let label = NSTextField(labelWithString: kind == .personal ? "Personal" : "Team")
            label.font = .systemFont(ofSize: 11, weight: .semibold)
            label.textColor = .secondaryLabelColor
            self.view.addArrangedSubview(label)
        }

        let text = NSTextView()
        text.isEditable = false
        text.font = .systemFont(ofSize: 13)
        text.string = note?.body ?? ""
        text.autoresizingMask = [.width]
        let scroll = NSScrollView()
        scroll.documentView = text
        scroll.hasVerticalScroller = true
        scroll.borderType = .bezelBorder
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.heightAnchor.constraint(greaterThanOrEqualToConstant: 70).isActive = true
        self.view.addArrangedSubview(scroll)
        scroll.widthAnchor.constraint(equalTo: self.view.widthAnchor).isActive = true
    }
}
