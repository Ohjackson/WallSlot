import SwiftUI

/// The panel's lock rows: the on/off switch, then what to do when locking and unlocking.
struct LockPanelSection: View {
    let store: SlotStore
    @Bindable var settings: SettingsStore
    /// Both pickers share one width, so a long choice ("Restore previous wallpaper") can't squeeze the row title.
    static let pickerWidth: CGFloat = 170

    var body: some View {
        PanelSection(title: L("Lock")) {
            PanelRow(title: L("Change on lock and unlock"), subtitle: LockText.summary(settings.settings.lock, store: store)) {
                PanelToggle(isOn: $settings.settings.lock.enabled)
            }
            Group {
                PanelRow(title: L("When locking"), indented: true) {
                    LockActionPicker(store: store, selection: $settings.settings.lock.onLock)
                        .frame(width: LockPanelSection.pickerWidth)
                }
                PanelRow(title: L("When unlocking"), indented: true) {
                    UnlockActionPicker(store: store, selection: $settings.settings.lock.onUnlock)
                        .frame(width: LockPanelSection.pickerWidth)
                }
            }
            .disabled(!settings.settings.lock.enabled)
        }
    }
}

/// Labels shared by the panel and the settings tab.
@MainActor
enum LockText {
    /// "3  Mountain", with "(empty)" for a slot without a picture.
    static func slotLabel(_ index: Int, store: SlotStore) -> String {
        guard let slot = store.slot(index) else { return L("Slot %d", index) }
        let label = "\(index)  \(slot.displayName)"
        return slot.isFilled ? label : L("%@ (empty)", label)
    }

    static func lockLabel(_ action: LockAction, store: SlotStore) -> String {
        switch action {
        case .none: L("Nothing")
        case .slot(let index): slotLabel(index, store: store)
        }
    }

    static func unlockLabel(_ action: UnlockAction, store: SlotStore) -> String {
        switch action {
        case .none: L("Nothing")
        case .restore: L("Restore previous wallpaper")
        case .slot(let index): slotLabel(index, store: store)
        case .followSchedule: L("Follow schedule")
        }
    }

    /// One line for the switch row, e.g. "Off · locking leaves the wallpaper alone" or
    /// "Locking: 2  Night · Unlocking: Restore previous wallpaper".
    static func summary(_ settings: LockSettings, store: SlotStore) -> String {
        guard settings.enabled else { return L("Off · locking leaves the wallpaper alone") }
        return L("Locking: %@ · Unlocking: %@", lockLabel(settings.onLock, store: store), unlockLabel(settings.onUnlock, store: store))
    }
}
