import AppKit
import SwiftUI

/// The Settings tabs. Lock has none: it is switched and set up entirely in the panel.
enum SettingsTab: Hashable {
    case slots, schedule, general
}

/// Which tab is showing, and which schedule editor, so the panel can open Settings at the right place.
@MainActor @Observable
final class SettingsNavigation {
    var tab: SettingsTab = .slots
    var scheduleEditor: ScheduleSettings.Mode = .timeRules
}

/// The Settings window: where slot pictures, time rules and the rotation list are made, plus General.
/// Turning things on and off happens in the panel.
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

    /// Opens the window, at `tab` when given (the schedule tab opens on the editor for the chosen mode).
    func show(tab: SettingsTab? = nil) {
        if let tab {
            navigation.tab = tab
            if tab == .schedule { navigation.scheduleEditor = settings.settings.schedule.chosenMode }
        }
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
            SlotsSettingsView(store: store, settings: settings)
                .tabItem { Label(L("Slots"), systemImage: "square.grid.3x3") }
                .tag(SettingsTab.slots)
            ScheduleSettingsView(store: store, settings: settings, editor: $navigation.scheduleEditor)
                .tabItem { Label(L("Schedule"), systemImage: "clock") }
                .tag(SettingsTab.schedule)
            GeneralSettingsView(settings: settings)
                .tabItem { Label(L("General"), systemImage: "gearshape") }
                .tag(SettingsTab.general)
        }
        .padding(20)
        .frame(width: 620, height: 520)
    }
}
