import AppKit
import GhostnoteEngine

/// The panel controller owns the engine, the watch on it, and the one floating panel that shows the chain.
/// It runs on the main actor, and each start of the engine needs a new watch, because `stop()` finishes every stream.
@MainActor
final class PanelController {
    private let engine = ContextEngine()
    private let panel: NSPanel
    private let textView = NSTextView()
    private var watchTask: Task<Void, Never>?
    private var watchID: UUID?
    private var content: PanelContent = .waiting

    var isRunning: Bool {
        self.watchTask != nil
    }

    var isPanelVisible: Bool {
        self.panel.isVisible
    }

    init() {
        self.panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 520, height: 160),
            styleMask: [.titled, .closable, .resizable, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        self.panel.title = "Ghostnote"
        self.panel.level = .floating
        self.panel.hidesOnDeactivate = false
        self.panel.isReleasedWhenClosed = false

        self.textView.isEditable = false
        self.textView.font = .monospacedSystemFont(ofSize: 13, weight: .regular)
        self.textView.autoresizingMask = [.width, .height]
        let scroll = NSScrollView()
        scroll.documentView = self.textView
        scroll.hasVerticalScroller = true
        self.panel.contentView = scroll
        self.panel.center()
        self.render()
    }

    func showPanel() {
        self.panel.orderFrontRegardless()
    }

    func hidePanel() {
        self.panel.orderOut(nil)
    }

    func start() async {
        guard self.isRunning == false else { return }

        await self.engine.start()
        let (id, stream) = await self.engine.watch()
        self.watchID = id
        self.content = .waiting
        self.render()
        self.watchTask = Task {
            for await chain in stream {
                self.content = PanelContent(chain)
                self.render()
            }
        }
    }

    func stop() async {
        guard self.isRunning else { return }

        self.watchTask?.cancel()
        self.watchTask = nil
        self.watchID = nil
        await self.engine.stop()
        self.content = .stopped
        self.render()
    }

    private func render() {
        self.textView.string = self.content.text
    }
}
