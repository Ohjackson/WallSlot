import AppKit

/// Menu items for lock / unlock. Rebuilt each time the menu opens.
@MainActor
enum LockMenuSection {
    static func items(store: SlotStore, settings: SettingsStore) -> [NSMenuItem] {
        let toggle = ActionMenuItem(title: "Change on lock / unlock") {
            settings.settings.lock.enabled.toggle()
        }
        toggle.state = settings.settings.lock.enabled ? .on : .off
        toggle.toolTip = LockText.summary(settings.settings.lock, store: store)
        return [toggle]
    }
}

/// Labels shared by the menu and the settings tab.
@MainActor
enum LockText {
    static func slotLabel(_ index: Int, store: SlotStore) -> String {
        guard let slot = store.slot(index) else { return "Slot \(index)" }
        let label = "\(index)  \(slot.displayName)"
        return slot.isFilled ? label : "\(label) (empty)"
    }

    /// One line describing the current setup, e.g. "On lock: 2  Night · On unlock: Restore previous wallpaper".
    static func summary(_ settings: LockSettings, store: SlotStore) -> String {
        let lock: String
        switch settings.onLock {
        case .none: lock = "None"
        case .slot(let index): lock = slotLabel(index, store: store)
        }
        let unlock: String
        switch settings.onUnlock {
        case .none: unlock = "None"
        case .restore: unlock = "Restore previous wallpaper"
        case .slot(let index): unlock = slotLabel(index, store: store)
        case .followSchedule: unlock = "Follow schedule"
        }
        return "On lock: \(lock) · On unlock: \(unlock)"
    }
}
