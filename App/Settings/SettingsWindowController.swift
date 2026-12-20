import AppKit

/// The settings window edits the personal folder, the optional team folder, the hotkey, and the author name.
/// Each change is saved at once, and nothing in it needs a permission.
@MainActor
final class SettingsWindowController: NSObject, NSTextFieldDelegate {
    private let settings: AppSettings
    private let window: NSWindow
    private let personalLabel = NSTextField(labelWithString: "")
    private let teamLabel = NSTextField(labelWithString: "")
    private let authorField = NSTextField()
    private var recorder: HotKeyRecorder?

    init(settings: AppSettings) {
        self.settings = settings
        self.window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 520, height: 200),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        super.init()

        self.window.title = "Ghostnote Settings"
        self.window.isReleasedWhenClosed = false
        self.build()
    }

    /// Brings the window forward. The app comes to the front here because the user asked for the window.
    func show() {
        self.refresh()
        NSApp.activate(ignoringOtherApps: true)
        self.window.center()
        self.window.makeKeyAndOrderFront(nil)
    }

    private func build() {
        let recorder = HotKeyRecorder(combo: self.settings.hotKey) { [weak self] combo in
            self?.settings.hotKey = combo
        }
        self.recorder = recorder

        self.personalLabel.lineBreakMode = .byTruncatingMiddle
        self.teamLabel.lineBreakMode = .byTruncatingMiddle
        self.authorField.delegate = self
        self.authorField.placeholderString = NSFullUserName()

        let choosePersonal = NSButton(title: "Choose…", target: self, action: #selector(SettingsWindowController.choosePersonal))
        let chooseTeam = NSButton(title: "Choose…", target: self, action: #selector(SettingsWindowController.chooseTeam))
        let clearTeam = NSButton(title: "Clear", target: self, action: #selector(SettingsWindowController.clearTeam))
        let teamButtons = NSStackView(views: [chooseTeam, clearTeam])
        teamButtons.spacing = 6

        let grid = NSGridView(views: [
            [NSTextField(labelWithString: "Personal folder"), self.personalLabel, choosePersonal],
            [NSTextField(labelWithString: "Team folder"), self.teamLabel, teamButtons],
            [NSTextField(labelWithString: "Hotkey"), recorder.view, NSView()],
            [NSTextField(labelWithString: "Author name"), self.authorField, NSView()],
        ])
        grid.rowSpacing = 10
        grid.columnSpacing = 10
        grid.column(at: 0).xPlacement = .trailing
        grid.column(at: 1).width = 260
        grid.translatesAutoresizingMaskIntoConstraints = false

        let content = NSView()
        content.addSubview(grid)
        NSLayoutConstraint.activate([
            grid.topAnchor.constraint(equalTo: content.topAnchor, constant: 20),
            grid.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 20),
            grid.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -20),
            grid.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -20),
        ])
        self.window.contentView = content
    }

    private func refresh() {
        self.personalLabel.stringValue = self.settings.personalFolder.path
        self.teamLabel.stringValue = self.settings.teamFolder?.path ?? "None. Only personal notes show."
        self.authorField.stringValue = self.settings.author
    }

    // MARK: - Actions

    @objc private func choosePersonal() {
        guard let url = self.pickFolder(start: self.settings.personalFolder) else { return }

        self.settings.personalFolder = url
        self.refresh()
    }

    @objc private func chooseTeam() {
        guard let url = self.pickFolder(start: self.settings.teamFolder ?? self.settings.personalFolder) else { return }

        self.settings.teamFolder = url
        self.refresh()
    }

    @objc private func clearTeam() {
        self.settings.teamFolder = nil
        self.refresh()
    }

    private func pickFolder(start: URL) -> URL? {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.directoryURL = start
        return panel.runModal() == .OK ? panel.url : nil
    }

    // MARK: - NSTextFieldDelegate

    /// An empty name goes back to the account's full name.
    func controlTextDidEndEditing(_ notification: Notification) {
        let name = self.authorField.stringValue.trimmingCharacters(in: .whitespaces)
        self.settings.author = name.isEmpty ? NSFullUserName() : name
        self.refresh()
    }
}
