import AppKit

/// Menu items for the schedule (status line, pause). Rebuilt each time the menu opens.
@MainActor
enum ScheduleMenuSection {
    static func items(store: SlotStore, settings: SettingsStore) -> [NSMenuItem] {
        []
    }
}
