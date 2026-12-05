import AppKit
import SwiftUI

/// The Settings tabs.
enum SettingsTab: Hashable {
    case slots, general
}

/// Which tab is showing, and a picture to add that the panel asked for, so Settings opens at the right place.
@MainActor @Observable
final class SettingsNavigation {
    var tab: SettingsTab = .slots
    /// Set by the panel's "Add Wallpaper"; the Slots tab opens that chooser for the slot, then clears it.
    var pendingPicture: SlotPictureRequest?
}

/// The Settings window: slot pictures and names, plus General. Lock switching is set in the panel.
@MainActor
final class SettingsWindow {
    private let store: SlotStore
    private let settings: SettingsStore
    private let navigation = SettingsNavigation()
    private var window: NSWindow?
    private var titleObservation: ObservationToken?

    init(store: SlotStore, settings: SettingsStore) {
        self.store = store
        self.settings = settings
    }

    /// Opens the picture chooser for the first empty slot, on the Slots tab. Does nothing when every slot is full.
    func addPicture(from source: SlotPictureSource) {
        guard let slot = store.slots.first(where: { !$0.isFilled }) else { return }
        navigation.pendingPicture = SlotPictureRequest(slot: slot.index, source: source)
        show(tab: .slots)
    }

    /// Opens the window, at `tab` when given.
    func show(tab: SettingsTab? = nil) {
        if let tab { navigation.tab = tab }
        if window == nil {
            let controller = NSHostingController(rootView: SettingsRootView(store: store, settings: settings, navigation: navigation))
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
    @Bindable var navigation: SettingsNavigation

    var body: some View {
        TabView(selection: $navigation.tab) {
            SlotsSettingsView(store: store, settings: settings, pendingPicture: $navigation.pendingPicture)
                .tabItem { Label(L("Slots"), systemImage: "square.grid.3x3") }
                .tag(SettingsTab.slots)
            GeneralSettingsView(settings: settings)
                .tabItem { Label(L("General"), systemImage: "gearshape") }
                .tag(SettingsTab.general)
        }
        .padding(20)
        .frame(width: 620, height: 520)
    }
}
