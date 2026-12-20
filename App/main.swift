import AppKit

MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    // The accessory policy keeps the Dock icon away, as LSUIElement does for a normal launch.
    app.setActivationPolicy(.accessory)

    withExtendedLifetime(delegate) {
        app.run()
    }
}
