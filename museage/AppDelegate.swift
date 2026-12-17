import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let store = UsageStore()
    private var statusItem: NSStatusItem?
    private let menu = NSMenu()
    private var preferencesWindow: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.setAccessibilityLabel("Rolling usage percentage")

        menu.autoenablesItems = false
        menu.delegate = self
        item.menu = menu
        statusItem = item

        store.onUpdate = { [weak self] in
            self?.render()
        }
        render()

        Task { await store.refresh() }
    }

    // MARK: - Status item

    private func render() {
        let symbol = NSImage(
            systemSymbolName: "gauge.open",
            variableValue: store.rollingUsedFraction,
            accessibilityDescription: "Rolling usage percentage"
        ) ?? NSImage(
            systemSymbolName: "gauge.medium",
            accessibilityDescription: "Rolling usage percentage"
        )
        symbol?.isTemplate = true

        statusItem?.button?.image = symbol
        statusItem?.button?.toolTip = store.errorMessage ?? "Rolling usage percentage"
    }

    // MARK: - Menu

    func menuNeedsUpdate(_ menu: NSMenu) {
        rebuildMenu()
    }

    private func rebuildMenu() {
        menu.removeAllItems()

        let hosting = NSHostingView(
            rootView: UsageSummaryView().environment(store)
        )
        let size = hosting.fittingSize
        hosting.frame = NSRect(origin: .zero, size: size)

        let summaryItem = NSMenuItem()
        summaryItem.view = hosting
        summaryItem.isEnabled = false
        menu.addItem(summaryItem)

        if !store.hasKey {
            menu.addItem(.separator())
            addAction("Add API Key…", #selector(openPreferences))
        }

        menu.addItem(.separator())
        addAction("Refresh Now", #selector(refreshNow), key: "r")
        addAction("Preferences…", #selector(openPreferences), key: ",")

        menu.addItem(.separator())
        addAction("Quit", #selector(quit), key: "q")
    }

    private func addAction(_ title: String, _ action: Selector, key: String = "") {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = self
        menu.addItem(item)
    }

    // MARK: - Actions

    @objc private func refreshNow() {
        Task { await store.refresh() }
    }

    @objc private func openPreferences() {
        showPreferences()
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }

    private func showPreferences() {
        if preferencesWindow == nil {
            let hostingController = NSHostingController(
                rootView: SettingsView().environment(store)
            )
            let window = NSWindow(contentViewController: hostingController)
            window.title = "OpenCode Go Preferences"
            window.styleMask = [.titled, .closable, .miniaturizable]
            window.setContentSize(NSSize(width: 460, height: 380))
            window.center()
            window.isReleasedWhenClosed = false
            preferencesWindow = window
        }

        guard let window = preferencesWindow else { return }
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }
}
