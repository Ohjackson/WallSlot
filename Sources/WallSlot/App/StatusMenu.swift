import AppKit

/// The menu bar item. The menu is rebuilt from each feature's section every time it opens.
@MainActor
final class StatusMenu: NSObject, NSMenuDelegate {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let menu = NSMenu()
    private let store: SlotStore
    private let settings: SettingsStore
    private let openSettings: () -> Void
    private var buttonObservation: ObservationToken?

    init(store: SlotStore, settings: SettingsStore, openSettings: @escaping () -> Void) {
        self.store = store
        self.settings = settings
        self.openSettings = openSettings
        super.init()
        menu.delegate = self
        menu.autoenablesItems = false
        statusItem.menu = menu
        statusItem.button?.imagePosition = .imageLeading
        buttonObservation = observeChanges { [weak self] in self?.updateButton() }
    }

    private func updateButton() {
        guard let button = statusItem.button else { return }
        button.image = MenuBarIcon.image()
        button.toolTip = "WallSlot"
        if settings.settings.general.showSlotNumber, let slot = store.currentSlot {
            button.title = " \(slot)"
            button.imagePosition = .imageLeading
        } else {
            button.title = ""
            button.imagePosition = .imageOnly
        }
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let sections = [
            SlotsMenuSection.items(store: store, settings: settings),
            ScheduleMenuSection.items(store: store, settings: settings),
            LockMenuSection.items(store: store, settings: settings),
        ]
        for section in sections where !section.isEmpty {
            section.forEach(menu.addItem)
            menu.addItem(.separator())
        }
        menu.addItem(ActionMenuItem(title: "Settings…", keyEquivalent: ",") { [weak self] in self?.openSettings() })
        menu.addItem(ActionMenuItem(title: "Quit WallSlot", keyEquivalent: "q") { NSApp.terminate(nil) })
    }
}

/// A menu item that runs a closure. It is its own target, so nothing else has to keep a target alive.
/// Features use it for their menu sections.
@MainActor
final class ActionMenuItem: NSMenuItem {
    private let handler: @MainActor () -> Void

    init(title: String, keyEquivalent: String = "", handler: @escaping @MainActor () -> Void) {
        self.handler = handler
        super.init(title: title, action: #selector(run), keyEquivalent: keyEquivalent)
        target = self
    }

    required init(coder: NSCoder) { fatalError("init(coder:) is not used") }

    @objc private func run() {
        handler()
    }
}
