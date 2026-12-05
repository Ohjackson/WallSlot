import SwiftUI

/// Settings tab: schedule mode, time rules and rotation.
struct ScheduleSettingsView: View {
    let store: SlotStore
    @Bindable var settings: SettingsStore

    var body: some View {
        Text("Schedule")
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
