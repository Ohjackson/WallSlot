import SwiftUI

/// Settings tab: the 3×3 slot grid.
struct SlotsSettingsView: View {
    let store: SlotStore
    @Bindable var settings: SettingsStore

    var body: some View {
        Text("Slots")
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
