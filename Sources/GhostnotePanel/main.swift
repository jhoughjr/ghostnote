import AppKit

MainActor.assumeIsolated {
    let app = NSApplication.shared
    // The accessory policy keeps the Dock icon away.
    app.setActivationPolicy(.accessory)

    let controller = PanelController()
    let menu = StatusMenu(controller: controller)
    controller.showPanel()
    Task {
        await controller.start()
    }

    withExtendedLifetime(menu) {
        app.run()
    }
}
