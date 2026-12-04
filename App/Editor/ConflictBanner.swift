import AppKit
import GhostnoteStore

/// The conflict banner tells the user that a save was refused because the file on disk is newer, and shows the note on disk.
/// The typed text stays in the editor until the user picks mine or the disk version.
@MainActor
final class ConflictBanner {
    let view = NSStackView()
    private let message = NSTextField(wrappingLabelWithString: "")
    private let diskText = NSTextView()
    private let diskScroll = NSScrollView()
    private let buttons = NSStackView()
    private let keepMine = NSButton(title: "Keep mine", target: nil, action: nil)
    private let useDisk = NSButton(title: "Use the disk version", target: nil, action: nil)
    private let onKeepMine: () -> Void
    private let onUseDisk: () -> Void

    init(onKeepMine: @escaping () -> Void, onUseDisk: @escaping () -> Void) {
        self.onKeepMine = onKeepMine
        self.onUseDisk = onUseDisk

        self.view.orientation = .vertical
        self.view.alignment = .leading
        self.view.spacing = 4
        self.view.isHidden = true

        self.message.font = .systemFont(ofSize: 11, weight: .semibold)
        self.message.textColor = .systemOrange
        self.diskText.isEditable = false
        self.diskText.font = .monospacedSystemFont(ofSize: 11, weight: .regular)
        self.diskScroll.documentView = self.diskText
        self.diskScroll.hasVerticalScroller = true
        self.diskScroll.borderType = .lineBorder
        self.diskScroll.translatesAutoresizingMaskIntoConstraints = false
        self.diskScroll.heightAnchor.constraint(equalToConstant: 56).isActive = true

        self.keepMine.target = self
        self.keepMine.action = #selector(ConflictBanner.keepMineClicked)
        self.useDisk.target = self
        self.useDisk.action = #selector(ConflictBanner.useDiskClicked)
        self.buttons.spacing = 8
        self.buttons.addArrangedSubview(self.keepMine)
        self.buttons.addArrangedSubview(self.useDisk)

        self.view.addArrangedSubview(self.message)
        self.view.addArrangedSubview(self.diskScroll)
        self.view.addArrangedSubview(self.buttons)
        self.diskScroll.widthAnchor.constraint(equalTo: self.view.widthAnchor).isActive = true
    }

    /// Shows the note on disk under a line that says why the save was refused.
    func show(disk: Note) {
        self.message.stringValue = "This note changed on disk, so the save was refused. Your text is kept until you pick one."
        self.diskText.string = disk.body
        self.diskScroll.isHidden = false
        self.buttons.isHidden = false
        self.view.isHidden = false
    }

    /// Shows a failed write. It has no disk version to pick, and the next typing tries the save again.
    func show(failure: String) {
        self.message.stringValue = failure
        self.diskScroll.isHidden = true
        self.buttons.isHidden = true
        self.view.isHidden = false
    }

    func hide() {
        self.view.isHidden = true
    }

    @objc private func keepMineClicked() {
        self.onKeepMine()
    }

    @objc private func useDiskClicked() {
        self.onUseDisk()
    }
}
