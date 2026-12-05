import AppKit

/// Menu items for lock / unlock. Rebuilt each time the menu opens.
@MainActor
enum LockMenuSection {
    static func items(store: SlotStore, settings: SettingsStore) -> [NSMenuItem] {
        []
    }
}
