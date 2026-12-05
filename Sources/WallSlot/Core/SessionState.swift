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
/// - `SlotStore` writes `lastApply`.
@MainActor @Observable
final class SessionState {
    /// True while the screen is locked.
    var isLocked = false

    var lastApply: AppliedChange?

    /// Records a change as `lastApply`.
    func record(_ change: AppliedChange) {
        lastApply = change
    }

    init() {}
}
