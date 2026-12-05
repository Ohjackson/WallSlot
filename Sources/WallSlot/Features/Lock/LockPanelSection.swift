import SwiftUI

/// The panel's lock switch. When on, it opens up to show what to do when locking and unlocking.
/// This is the only place these are set; Settings has no Lock tab.
struct LockPanelSection: View {
    let store: SlotStore
    @Bindable var settings: SettingsStore
    /// Both pickers share one width, so a long choice ("Restore previous wallpaper") can't squeeze the row title.
    static let pickerWidth: CGFloat = 170

    private var lock: LockSettings { settings.settings.lock }

    var body: some View {
        PanelSection(title: L("Lock")) {
            PanelRow(
                title: L("Change on lock and unlock"),
                subtitle: lock.enabled ? nil : L("Off · locking leaves the wallpaper alone")
            ) {
                HStack(spacing: 8) {
                    PanelInfoIcon(text: L("macOS draws the lock screen from the desktop wallpaper, and may have done so before WallSlot hears about the lock. A slot applied when locking always changes the desktop, but may not show on the lock screen itself."))
                    PanelToggle(isOn: $settings.settings.lock.enabled.animation(.snappy(duration: 0.2)))
                }
            }
            if lock.enabled {
                PanelRow(title: L("When locking"), indented: true) {
                    LockActionPicker(store: store, selection: $settings.settings.lock.onLock)
                        .frame(width: LockPanelSection.pickerWidth)
                }
                PanelRow(title: L("When unlocking"), indented: true) {
                    UnlockActionPicker(store: store, selection: $settings.settings.lock.onUnlock)
                        .frame(width: LockPanelSection.pickerWidth)
                }
                if lock.onUnlock == .followSchedule && !settings.settings.schedule.isOn {
                    PanelNote(text: L("Follow schedule does nothing while the schedule is off."))
                }
            }
        }
    }
}

/// "Nothing" or a slot.
struct LockActionPicker: View {
    let store: SlotStore
    @Binding var selection: LockAction

    var body: some View {
        Picker(L("When locking"), selection: $selection) {
            Text(LockText.lockLabel(.none, store: store)).tag(LockAction.none)
            Divider()
            ForEach(store.slots) { slot in
                Text(LockText.slotLabel(slot.index, store: store))
                    .tag(LockAction.slot(slot.index))
                    .disabled(!slot.isFilled)
            }
        }
        .labelsHidden()
        .pickerStyle(.menu)
    }
}

/// "Nothing", "Restore previous wallpaper", "Follow schedule" or a slot.
struct UnlockActionPicker: View {
    let store: SlotStore
    @Binding var selection: UnlockAction

    var body: some View {
        Picker(L("When unlocking"), selection: $selection) {
            Text(LockText.unlockLabel(.none, store: store)).tag(UnlockAction.none)
            Text(LockText.unlockLabel(.restore, store: store)).tag(UnlockAction.restore)
            Text(LockText.unlockLabel(.followSchedule, store: store)).tag(UnlockAction.followSchedule)
            Divider()
            ForEach(store.slots) { slot in
                Text(LockText.slotLabel(slot.index, store: store))
                    .tag(UnlockAction.slot(slot.index))
                    .disabled(!slot.isFilled)
            }
        }
        .labelsHidden()
        .pickerStyle(.menu)
    }
}

/// Labels for the lock pickers.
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
}
