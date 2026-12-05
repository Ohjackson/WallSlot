import SwiftUI

/// Settings tab: what to do on lock and unlock.
struct LockSettingsView: View {
    let store: SlotStore
    @Bindable var settings: SettingsStore

    var body: some View {
        Form {
            Section {
                Toggle("Change wallpaper on lock / unlock", isOn: $settings.settings.lock.enabled)
            }
            Section {
                Picker("When locking", selection: $settings.settings.lock.onLock) {
                    Text("None").tag(LockAction.none)
                    Divider()
                    ForEach(store.slots) { slot in
                        Text(LockText.slotLabel(slot.index, store: store))
                            .tag(LockAction.slot(slot.index))
                            .disabled(!slot.isFilled)
                    }
                }
                Picker("When unlocking", selection: $settings.settings.lock.onUnlock) {
                    Text("None").tag(UnlockAction.none)
                    Text("Restore previous wallpaper").tag(UnlockAction.restore)
                    Text("Follow schedule").tag(UnlockAction.followSchedule)
                    Divider()
                    ForEach(store.slots) { slot in
                        Text(LockText.slotLabel(slot.index, store: store))
                            .tag(UnlockAction.slot(slot.index))
                            .disabled(!slot.isFilled)
                    }
                }
                if settings.settings.lock.onUnlock == .followSchedule {
                    Text("Applies the slot the schedule wants at the moment you unlock. Does nothing while the schedule is off.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .disabled(!settings.settings.lock.enabled)
            Section {
                Text("""
                    macOS draws the lock screen from the desktop wallpaper, and may have done so before WallSlot \
                    hears about the lock. A slot applied when locking always changes the desktop, but may not show \
                    on the lock screen itself.
                    """)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}
