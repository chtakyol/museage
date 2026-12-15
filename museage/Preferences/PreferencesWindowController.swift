import AppKit
import SwiftUI

@MainActor
final class PreferencesWindowController: NSWindowController {
    convenience init(store: UsageStore) {
        let root = SettingsView().environment(store)
        let hostingController = NSHostingController(rootView: root)

        let window = NSWindow(contentViewController: hostingController)
        window.title = "OpenCode Go Preferences"
        window.styleMask = [.titled, .closable, .miniaturizable]
        window.setContentSize(NSSize(width: 460, height: 380))
        window.center()
        window.isReleasedWhenClosed = false

        self.init(window: window)
    }
}
