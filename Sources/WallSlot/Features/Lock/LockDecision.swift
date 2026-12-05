import Foundation

/// A wallpaper change made by the Lock feature.
enum LockChange: Equatable, Sendable {
    /// Apply slot N.
    case slot(Int)
    /// Put back the snapshot taken at lock time.
    case restore
}

/// What to do for one lock / unlock event.
enum LockStep: Equatable, Sendable {
    /// A duplicate event (already locked / already unlocked): do nothing at all.
    case ignore
    /// Handle the event, changing the wallpaper first when `change` is set.
    case handle(change: LockChange?)
}

/// The pure decision rules for lock and unlock. No side effects, so they are tested directly.
enum LockDecision {
    /// The screen locked. `isLocked` is the state before this event.
    static func onLock(settings: LockSettings, isLocked: Bool, isFilled: (Int) -> Bool) -> LockStep {
        guard !isLocked else { return .ignore }
        guard settings.enabled, case .slot(let index) = settings.onLock, isFilled(index) else {
            return .handle(change: nil)
        }
        return .handle(change: .slot(index))
    }

    /// The screen unlocked. `isLocked` is the state before this event.
    /// `scheduledSlot` is only called for "follow the schedule".
    static func onUnlock(
        settings: LockSettings,
        isLocked: Bool,
        hasSnapshot: Bool,
        isFilled: (Int) -> Bool,
        scheduledSlot: () -> Int?
    ) -> LockStep {
        guard isLocked else { return .ignore }
        guard settings.enabled else { return .handle(change: nil) }
        switch settings.onUnlock {
        case .none:
            return .handle(change: nil)
        case .restore:
            return .handle(change: hasSnapshot ? .restore : nil)
        case .slot(let index):
            return .handle(change: isFilled(index) ? .slot(index) : nil)
        case .followSchedule:
            guard let index = scheduledSlot(), isFilled(index) else { return .handle(change: nil) }
            return .handle(change: .slot(index))
        }
    }
}
