import AppKit
import SwiftUI

/// The menu bar item. A click opens the panel under it (the app's main UI); a right-click shows Settings… and Quit.
/// The panel closes on a click outside it, on Escape, or when another app takes focus.
@MainActor
final class StatusPanelController: NSObject {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let store: SlotStore
    private let settings: SettingsStore
    private let openSettings: (SettingsTab?) -> Void
    private let addPicture: (SlotPictureSource) -> Void

    private var panel: StatusPanel?
    private var clickMonitor: Any?
    private var observers: [NSObjectProtocol] = []
    private var buttonObservation: ObservationToken?

    init(store: SlotStore, settings: SettingsStore, openSettings: @escaping (SettingsTab?) -> Void,
        addPicture: @escaping (SlotPictureSource) -> Void
    ) {
        self.store = store
        self.settings = settings
        self.openSettings = openSettings
        self.addPicture = addPicture
        super.init()
        if let button = statusItem.button {
            button.target = self
            button.action = #selector(buttonClicked)
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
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

    @objc private func buttonClicked() {
        if NSApp.currentEvent?.type == .rightMouseUp {
            showContextMenu()
        } else if panel?.isVisible == true {
            closePanel()
        } else {
            showPanel()
        }
    }

    // MARK: Panel

    func showPanel() {
        let panel = self.panel ?? makePanel()
        self.panel = panel
        if let view = panel.contentViewController?.view {
            view.layoutSubtreeIfNeeded()
            panel.setContentSize(view.fittingSize)
        }
        position(panel)
        panel.makeKeyAndOrderFront(nil)
        panel.invalidateShadow()
        statusItem.button?.highlight(true)

        clickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            MainActor.assumeIsolated { self?.closePanelUnlessPressingButton() }
        }
    }

    func closePanel() {
        guard let panel, panel.isVisible else { return }
        panel.orderOut(nil)
        statusItem.button?.highlight(false)
        if let clickMonitor { NSEvent.removeMonitor(clickMonitor) }
        clickMonitor = nil
    }

    /// A press on the status item takes focus from the panel before the button's action runs.
    /// Closing here would let that action reopen the panel, so leave it to the button to toggle.
    private func closePanelUnlessPressingButton() {
        if NSEvent.pressedMouseButtons != 0, buttonFrameOnScreen()?.contains(NSEvent.mouseLocation) == true { return }
        closePanel()
    }

    private func makePanel() -> StatusPanel {
        let root = StatusPanelView(
            store: store,
            settings: settings,
            openSettings: { [weak self] tab in
                self?.closePanel()
                self?.openSettings(tab)
            },
            addPicture: { [weak self] source in
                self?.closePanel()
                self?.addPicture(source)
            },
            quit: { NSApp.terminate(nil) }
        )
        let controller = NSHostingController(rootView: root)
        controller.sizingOptions = [.preferredContentSize]
        let panel = StatusPanel()
        panel.contentViewController = controller
        panel.onCancel = { [weak self] in self?.closePanel() }

        let center = NotificationCenter.default
        observers.append(center.addObserver(forName: NSWindow.didResignKeyNotification, object: panel, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.closePanelUnlessPressingButton() }
        })
        // The panel grows and shrinks with its content (e.g. a section opening or closing); keep it pinned under the menu bar.
        observers.append(center.addObserver(forName: NSWindow.didResizeNotification, object: panel, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, let panel = self.panel else { return }
                self.position(panel)
                panel.invalidateShadow()
            }
        })
        return panel
    }

    /// Top edge just under the menu bar; left edge at the status item, kept on screen.
    private func position(_ panel: NSPanel) {
        let size = panel.frame.size
        let anchor = buttonFrameOnScreen()
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { $0.frame.contains(anchor?.origin ?? mouse) } ?? NSScreen.main
        guard let visible = screen?.visibleFrame else { return }

        let gap: CGFloat = 6
        var x = (anchor?.minX ?? mouse.x - 20)
        x = min(x, visible.maxX - size.width - gap)
        x = max(x, visible.minX + gap)
        let y = visible.maxY - gap - size.height
        panel.setFrameOrigin(NSPoint(x: x, y: y))
    }

    private func buttonFrameOnScreen() -> NSRect? {
        guard let button = statusItem.button, let window = button.window else { return nil }
        let frame = window.convertToScreen(button.convert(button.bounds, to: nil))
        return frame.width > 0 && NSScreen.screens.contains(where: { $0.frame.intersects(frame) }) ? frame : nil
    }

    // MARK: Right-click menu

    private func showContextMenu() {
        closePanel()
        let menu = NSMenu()
        menu.addItem(ActionMenuItem(title: L("Settings…"), keyEquivalent: ",") { [weak self] in self?.openSettings(nil) })
        menu.addItem(.separator())
        menu.addItem(ActionMenuItem(title: L("Quit WallSlot"), keyEquivalent: "q") { NSApp.terminate(nil) })
        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }
}

/// Borderless, non-activating panel: it takes clicks without bringing WallSlot to the front.
final class StatusPanel: NSPanel {
    var onCancel: (() -> Void)?

    init() {
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: PanelMetrics.width, height: 400),
            styleMask: [.borderless, .nonactivatingPanel, .fullSizeContentView],
            backing: .buffered,
            defer: true
        )
        isFloatingPanel = true
        level = .statusBar
        backgroundColor = .clear
        isOpaque = false
        hasShadow = true
        isMovable = false
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        animationBehavior = .utilityWindow
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    override func cancelOperation(_ sender: Any?) {
        onCancel?()
    }
}

/// A menu item that runs a closure. It is its own target, so nothing else has to keep a target alive.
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
