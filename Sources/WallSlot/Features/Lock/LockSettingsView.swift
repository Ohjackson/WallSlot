import SwiftUI

/// Settings tab: what to do on lock and unlock.
struct LockSettingsView: View {
    let store: SlotStore
    @Bindable var settings: SettingsStore

    var body: some View {
        Text("Lock")
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
