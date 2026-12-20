import AppKit
import GhostnoteEngine
import GhostnoteStore

/// The panel controller owns the engine, the watch on it, and the one panel that shows the notes of the current context.
/// An unpinned panel shows the context it opened on and hides when it loses the key. A pinned panel stays and follows the context.
/// A chain that arrives never makes the panel key, so an update takes no focus from the front app.
@MainActor
final class PanelController: NSObject, NSWindowDelegate {
    private let engine = ContextEngine()
    private let library: NoteLibrary
    private let panel = NotePanel()
    private let pinButton = NSButton(checkboxWithTitle: "Pin", target: nil, action: nil)
    private var watchTask: Task<Void, Never>?
    private var refreshTask: Task<Void, Never>?
    private var chain: ContextChain?
    private var editors: [NoteEditor] = []

    /// Called with whether the current context has a note, each time the chain or a note changes.
    var onMarkChange: ((Bool) -> Void)?

    var isPinned: Bool {
        self.pinButton.state == .on
    }

    var isPanelVisible: Bool {
        self.panel.isVisible
    }

    init(library: NoteLibrary) {
        self.library = library
        super.init()

        self.pinButton.target = self
        self.pinButton.action = #selector(PanelController.pinChanged)
        self.panel.delegate = self
        self.panel.onCancel = { [weak self] in
            guard let self, self.isPinned == false else { return }

            self.hidePanel()
        }
        self.panel.center()
    }

    func start() async {
        guard self.watchTask == nil else { return }

        await self.engine.start()
        let (_, stream) = await self.engine.watch()
        self.watchTask = Task {
            for await chain in stream {
                self.receive(chain)
            }
        }
    }

    /// Shows the panel on the current context at once, and makes it key so the user can type.
    func showPanel() {
        self.refresh(updatesPanel: true)
        self.panel.makeKeyAndOrderFront(nil)
    }

    func hidePanel() {
        self.panel.orderOut(nil)
        Task {
            await self.flush()
        }
    }

    /// Saves every editor that has typed text waiting, for a hide or a quit.
    func flush() async {
        for editor in self.editors {
            await editor.flush()
        }
    }

    func togglePanel() {
        if self.isPanelVisible {
            self.hidePanel()
        } else {
            self.showPanel()
        }
    }

    /// Reads the notes again after a folder change in the settings.
    func libraryChanged() {
        self.refresh(updatesPanel: self.isPanelVisible)
        Task {
            await self.updateMark()
        }
    }

    /// Looks the notes of the current chain up again and tells the menu whether any scope has one.
    func updateMark() async {
        guard let chain = self.chain else { return }

        let model = PanelModel(chain: chain, kinds: self.library.kinds)
        var hasNote = false
        for section in model.sections {
            guard let key = section.key else { continue }

            if await self.library.notes(for: key).isEmpty == false {
                hasNote = true
            }
        }
        guard chain == self.chain else { return } // A newer chain arrived while the notes were read.

        self.onMarkChange?(hasNote)
    }

    private func receive(_ chain: ContextChain) {
        self.chain = chain
        Task {
            await self.updateMark()
        }
        self.refresh(updatesPanel: self.isPanelVisible && self.isPinned)
    }

    private func refresh(updatesPanel: Bool) {
        guard updatesPanel, let chain = self.chain else { return }

        self.refreshTask?.cancel()
        self.refreshTask = Task {
            await self.flush()
            // A refused save keeps its text on screen, so the panel does not rebuild until the user picks.
            guard self.editors.contains(where: \.hasConflict) == false else { return }

            let model = PanelModel(chain: chain, kinds: self.library.kinds)
            var loaded: [[FolderKind: Note]] = []
            for section in model.sections {
                if let key = section.key {
                    loaded.append(await self.library.notes(for: key))
                } else {
                    loaded.append([:])
                }
            }
            guard Task.isCancelled == false else { return }

            self.assemble(model, notes: loaded)
        }
    }

    // MARK: - Building the panel

    private func assemble(_ model: PanelModel, notes: [[FolderKind: Note]]) {
        let root = NSStackView()
        root.orientation = .vertical
        root.alignment = .leading
        root.spacing = 8
        root.edgeInsets = NSEdgeInsets(top: 8, left: 12, bottom: 12, right: 12)
        root.addArrangedSubview(self.pinButton)
        self.editors = []

        if model.showsPermissionRow {
            root.addArrangedSubview(self.permissionRow())
        }

        for (section, found) in zip(model.sections, notes) {
            let header = NSTextField(labelWithString: "\(section.level)  \(section.detail)")
            header.font = .systemFont(ofSize: 11, weight: .semibold)
            header.textColor = .secondaryLabelColor
            header.lineBreakMode = .byTruncatingMiddle
            root.addArrangedSubview(header)
            header.widthAnchor.constraint(equalTo: root.widthAnchor, constant: -24).isActive = true

            guard let key = section.key else { continue }

            let columns = NSStackView()
            columns.orientation = .horizontal
            columns.distribution = .fillEqually
            columns.alignment = .top
            columns.spacing = 8
            for kind in section.kinds {
                let editor = NoteEditor(key: key, kind: kind, note: found[kind], labelled: model.labelsColumns, library: self.library)
                editor.onSaved = { [weak self] in
                    Task {
                        await self?.updateMark()
                    }
                }
                self.editors.append(editor)
                columns.addArrangedSubview(editor.view)
            }
            root.addArrangedSubview(columns)
            columns.widthAnchor.constraint(equalTo: root.widthAnchor, constant: -24).isActive = true
        }

        self.panel.contentView = root
    }

    /// The row that opens the Accessibility setting, shown when the document scope reads no permission.
    private func permissionRow() -> NSView {
        let label = NSTextField(wrappingLabelWithString: "Ghostnote needs the Accessibility permission to read the document or web page of the front app.")
        label.font = .systemFont(ofSize: 12)
        let button = NSButton(title: "Open Accessibility settings", target: self, action: #selector(PanelController.openAccessibility))
        let row = NSStackView(views: [label, button])
        row.orientation = .horizontal
        row.alignment = .centerY
        row.spacing = 8
        return row
    }

    // MARK: - Actions

    @objc private func pinChanged() {
        // Pinning on a panel that shows an older context brings it to the current one.
        if self.isPinned {
            self.refresh(updatesPanel: true)
        }
    }

    @objc private func openAccessibility() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") else { return }

        NSWorkspace.shared.open(url)
    }

    // MARK: - NSWindowDelegate

    func windowDidResignKey(_ notification: Notification) {
        guard self.isPinned == false else { return }

        self.hidePanel()
    }
}
