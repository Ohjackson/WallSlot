import SwiftUI

/// Settings tab: what to do on lock and unlock.
struct LockSettingsView: View {
    let store: SlotStore
    @Bindable var settings: SettingsStore

    var body: some View {
        Form {
            Section {
                Toggle(L("Change wallpaper on lock and unlock"), isOn: $settings.settings.lock.enabled)
            }
            Section {
                LabeledContent(L("When locking")) {
                    LockActionPicker(store: store, selection: $settings.settings.lock.onLock)
                }
                LabeledContent(L("When unlocking")) {
                    UnlockActionPicker(store: store, selection: $settings.settings.lock.onUnlock)
                }
                if settings.settings.lock.onUnlock == .followSchedule {
                    Text(L("Applies the slot the schedule wants at the moment you unlock. Does nothing while the schedule is off."))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .disabled(!settings.settings.lock.enabled)
            Section {
                Text(L("macOS draws the lock screen from the desktop wallpaper, and may have done so before WallSlot hears about the lock. A slot applied when locking always changes the desktop, but may not show on the lock screen itself."))
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}

/// "Nothing" or a slot. Used by the Lock tab and the panel.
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

/// "Nothing", "Restore previous wallpaper", "Follow schedule" or a slot. Used by the Lock tab and the panel.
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
