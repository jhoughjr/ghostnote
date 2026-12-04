import AppKit
import GhostnoteEngine
import GhostnoteStore
import os

/// A note editor edits the note of one folder kind for one scope, and saves it after a short pause through the store's versioned save.
/// A note is made only when the user types in an empty editor, never on open (R-006-01).
/// A refused stale save shows the banner and keeps the typed text until the user picks one, and nothing is written meanwhile.
@MainActor
final class NoteEditor: NSObject, NSTextViewDelegate {
    private static let logger = Logger(subsystem: "ghostnote", category: "editor")

    /// The pause after the last keystroke before a save, so a burst of typing is one version.
    private static let pause = Duration.milliseconds(800)

    let view = NSStackView()

    /// Called after each write, so the menu mark follows a note that was just made.
    var onSaved: (() -> Void)?
    private let textView = EditorTextView()
    private let store: NoteStore
    private let folder: NoteFolder?
    private let key: ScopeKey
    private var banner: ConflictBanner?
    private var note: Note?
    private var conflict: Note?
    private var pause: Task<Void, Never>?
    private var writing: Task<Void, Never>?
    private var isDirty = false

    /// True while a refused save waits for the user's pick, so the panel keeps this editor on screen.
    var hasConflict: Bool {
        self.conflict != nil
    }

    init(key: ScopeKey, kind: FolderKind, note: Note?, labelled: Bool, library: NoteLibrary) {
        self.key = key
        self.note = note
        self.store = library.store
        self.folder = library.folder(for: kind)
        super.init()

        self.view.orientation = .vertical
        self.view.alignment = .leading
        self.view.spacing = 2

        if labelled {
            let label = NSTextField(labelWithString: kind == .personal ? "Personal" : "Team")
            label.font = .systemFont(ofSize: 11, weight: .semibold)
            label.textColor = .secondaryLabelColor
            self.view.addArrangedSubview(label)
        }

        let banner = ConflictBanner(
            onKeepMine: { [weak self] in self?.keepMine() },
            onUseDisk: { [weak self] in self?.useDisk() }
        )
        self.banner = banner
        self.view.addArrangedSubview(banner.view)
        banner.view.widthAnchor.constraint(equalTo: self.view.widthAnchor).isActive = true

        self.textView.delegate = self
        self.textView.placeholder = kind == .personal ? "Type to make a personal note" : "Type to make a team note"
        self.textView.string = note?.body ?? ""
        self.restyle()
        let scroll = NSScrollView()
        scroll.documentView = self.textView
        scroll.hasVerticalScroller = true
        scroll.borderType = .bezelBorder
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.heightAnchor.constraint(greaterThanOrEqualToConstant: 70).isActive = true
        self.view.addArrangedSubview(scroll)
        scroll.widthAnchor.constraint(equalTo: self.view.widthAnchor).isActive = true
    }

    /// Saves what is typed now, and returns when the write has finished.
    func flush() async {
        self.pause?.cancel()
        self.pause = nil
        await self.save()
    }

    // MARK: - NSTextViewDelegate

    func textDidChange(_ notification: Notification) {
        self.restyle()
        self.isDirty = true
        self.pause?.cancel()
        self.pause = Task {
            try? await Task.sleep(for: NoteEditor.pause)
            guard Task.isCancelled == false else { return }

            await self.save()
        }
    }

    private func restyle() {
        guard let storage = self.textView.textStorage else { return }

        MarkdownTheme.apply(MarkdownStyler.spans(in: self.textView.string), to: storage)
    }

    // MARK: - Saving

    /// Waits for a write in flight and does not start a second one, because the running write reads the text again before it ends.
    private func save() async {
        if let writing = self.writing {
            await writing.value
            return
        }
        guard self.isDirty, self.conflict == nil else { return }

        let task = Task {
            await self.drain()
        }
        self.writing = task
        await task.value
    }

    private func drain() async {
        while self.isDirty, self.conflict == nil {
            self.isDirty = false
            let body = self.textView.string
            do {
                try await self.write(body)
                self.banner?.hide()
                self.onSaved?()
            } catch StoreError.stale(let current) {
                self.hold(current)
            } catch StoreError.exists(let existing) {
                self.hold(existing) // Another tool made the note after the editor opened empty.
            } catch {
                NoteEditor.logger.error("The save failed: \(String(describing: error), privacy: .public)")
                self.banner?.show(failure: "The save failed: \(error)")
            }
        }
        self.writing = nil
    }

    private func write(_ body: String) async throws {
        if var note = self.note {
            note.body = body
            self.note = try await self.store.save(note)
            return
        }

        // An empty editor makes no note until the user types.
        guard body.isEmpty == false, let folder = self.folder else { return }

        self.note = try await self.store.create(self.key, body: body, in: folder)
    }

    private func hold(_ disk: Note) {
        self.conflict = disk
        self.banner?.show(disk: disk)
    }

    // MARK: - The user's pick

    /// Saves the typed text over the note on disk, as the next version after it.
    private func keepMine() {
        guard let disk = self.conflict else { return }

        self.note = disk
        self.conflict = nil
        self.isDirty = true
        self.banner?.hide()
        Task {
            await self.save()
        }
    }

    /// Replaces the typed text with the note on disk.
    private func useDisk() {
        guard let disk = self.conflict else { return }

        self.note = disk
        self.conflict = nil
        self.isDirty = false
        self.textView.string = disk.body
        self.restyle()
        self.banner?.hide()
    }
}
