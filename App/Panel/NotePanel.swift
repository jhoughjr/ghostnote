import AppKit

/// The note panel is a floating panel that can take keys without making Ghostnote the front app.
/// It never becomes the main window, so the front app keeps its place while the user types a note.
final class NotePanel: NSPanel {
    var onCancel: (() -> Void)?

    override var canBecomeKey: Bool { true }

    override var canBecomeMain: Bool { false }

    init() {
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 560, height: 360),
            styleMask: [.titled, .closable, .resizable, .utilityWindow, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        self.title = "Ghostnote"
        self.level = .floating
        self.hidesOnDeactivate = false
        self.isReleasedWhenClosed = false
        self.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
    }

    /// Escape closes an unpinned panel and leaves a pinned one.
    override func cancelOperation(_ sender: Any?) {
        self.onCancel?()
    }
}
