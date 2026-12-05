import Foundation

/// Watches screen lock / unlock and applies the configured slots.
@MainActor
final class LockWatcher {
    /// Called once at launch from `AppDelegate`.
    static func start(store: SlotStore, settings: SettingsStore, session: SessionState) {}
}
