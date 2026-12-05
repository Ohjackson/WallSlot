import AppKit
import SwiftUI

/// The Settings window with one tab per feature plus General.
@MainActor
final class SettingsWindow {
    private let store: SlotStore
    private let settings: SettingsStore
    private var window: NSWindow?
    private var titleObservation: ObservationToken?

    init(store: SlotStore, settings: SettingsStore) {
        self.store = store
        self.settings = settings
    }

    func show() {
        if window == nil {
            let controller = NSHostingController(rootView: SettingsRootView(store: store, settings: settings))
            let window = NSWindow(contentViewController: controller)
            titleObservation = observeChanges { [weak window] in window?.title = L("WallSlot Settings") }
            window.styleMask = [.titled, .closable, .miniaturizable]
            window.isReleasedWhenClosed = false
            window.setContentSize(NSSize(width: 620, height: 520))
            window.center()
            self.window = window
        }
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
    }
}

struct SettingsRootView: View {
    let store: SlotStore
    let settings: SettingsStore

    var body: some View {
        TabView {
            SlotsSettingsView(store: store, settings: settings)
                .tabItem { Label(L("Slots"), systemImage: "square.grid.3x3") }
            LockSettingsView(store: store, settings: settings)
                .tabItem { Label(L("Lock"), systemImage: "lock") }
            ScheduleSettingsView(store: store, settings: settings)
                .tabItem { Label(L("Schedule"), systemImage: "clock") }
            GeneralSettingsView(settings: settings)
                .tabItem { Label(L("General"), systemImage: "gearshape") }
        }
        .padding(20)
        .frame(width: 620, height: 520)
    }
}
