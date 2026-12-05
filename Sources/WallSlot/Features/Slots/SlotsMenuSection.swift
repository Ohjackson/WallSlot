import AppKit

/// Menu items for the slots (top of the menu). Rebuilt each time the menu opens.
@MainActor
enum SlotsMenuSection {
    static func items(store: SlotStore, settings: SettingsStore) -> [NSMenuItem] {
        []
    }
}
