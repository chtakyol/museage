import AppKit
import SwiftUI

@MainActor
final class StatusItemController: NSObject, NSMenuDelegate {
    var onOpenPreferences: (@MainActor () -> Void)?

    private let store: UsageStore
    private let statusItem: NSStatusItem
    private let menu = NSMenu()

    init(store: UsageStore) {
        self.store = store
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        super.init()

        configureButton()
        configureMenu()

        store.onUpdate = { [weak self] in
            self?.render()
        }
        render()
    }

    // MARK: - Status item

    private func configureButton() {
        guard let button = statusItem.button else { return }

        button.setAccessibilityLabel("Rolling usage percentage")
    }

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
        
        statusItem.button?.image = symbol
        statusItem.button?.toolTip = store.errorMessage ?? "Rolling usage percentage"
    }

    // MARK: - Menu

    private func configureMenu() {
        menu.autoenablesItems = false
        menu.delegate = self
        statusItem.menu = menu
    }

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
        onOpenPreferences?()
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}
