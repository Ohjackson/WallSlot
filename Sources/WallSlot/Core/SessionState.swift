import Foundation
import Observation

/// The last wallpaper change: which slot (nil for a restore), why, and when.
struct AppliedChange: Equatable, Sendable {
    var slot: Int?
    var reason: ApplyReason
    var date: Date
}

/// Runtime state shared between features. Not saved.
/// - Lock writes `isLocked`.
/// - `SlotStore` writes `lastApply` and `lastManualChange`.
/// - Schedule reads all of them and provides `scheduledSlot`, which Lock calls for "follow the schedule" on unlock.
@MainActor @Observable
final class SessionState {
    static let lockDidChange = Notification.Name("WallSlot.lockDidChange")

    /// True while the screen is locked. Posts `lockDidChange` (object: self) after every change,
    /// so set it after the lock / unlock action has been applied.
    var isLocked = false {
        didSet {
            if isLocked != oldValue {
                if isLocked { lockedAt = Date() }
                NotificationCenter.default.post(name: Self.lockDidChange, object: self)
            }
        }
    }

    /// When the current (or last) lock started.
    private(set) var lockedAt: Date?

    var lastManualChange: Date?
    var lastApply: AppliedChange?

    /// Recent wallpaper changes, newest first, for the panel's "Recent activity". Kept in memory only.
    private(set) var history: [AppliedChange] = []
    static let historyLimit = 20

    /// Records a change as `lastApply` and at the top of `history`.
    func record(_ change: AppliedChange) {
        lastApply = change
        if change.reason == .manual { lastManualChange = change.date }
        history.insert(change, at: 0)
        if history.count > Self.historyLimit { history.removeLast(history.count - Self.historyLimit) }
    }

    /// The slot the schedule wants for a given moment, or nil when the schedule is off or has no answer.
    /// Set by `ScheduleEngine.start`.
    @ObservationIgnored var scheduledSlot: (@MainActor (Date) -> Int?)?

    init() {}
}
