import Foundation

/// Applies slots on a schedule (time rules or rotation).
@MainActor
final class ScheduleEngine {
    /// Called once at launch from `AppDelegate`. Should also set `session.scheduledSlot`.
    static func start(store: SlotStore, settings: SettingsStore, session: SessionState) {}
}
