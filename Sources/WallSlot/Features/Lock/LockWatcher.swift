import AppKit

/// Watches screen lock / unlock and hands each event to a `LockController`.
/// - `com.apple.screenIsLocked` / `com.apple.screenIsUnlocked` distributed notifications.
/// - `NSWorkspace` session resign / become active as a fallback (fast user switching).
/// Both can fire for the same lock; the controller ignores the duplicate.
@MainActor
final class LockWatcher {
    private static var shared: LockWatcher?

    /// Called once at launch from `AppDelegate`.
    static func start(store: SlotStore, settings: SettingsStore, session: SessionState) {
        guard shared == nil else { return }
        shared = LockWatcher(controller: LockController(store: store, settings: settings, session: session))
    }

    private let controller: LockController
    private var observers: [(NotificationCenter, NSObjectProtocol)] = []

    private init(controller: LockController) {
        self.controller = controller

        let distributed = DistributedNotificationCenter.default()
        observe(distributed, Notification.Name("com.apple.screenIsLocked")) { $0.screenLocked() }
        observe(distributed, Notification.Name("com.apple.screenIsUnlocked")) { $0.screenUnlocked() }

        let workspace = NSWorkspace.shared.notificationCenter
        observe(workspace, NSWorkspace.sessionDidResignActiveNotification) { $0.screenLocked() }
        observe(workspace, NSWorkspace.sessionDidBecomeActiveNotification) { $0.screenUnlocked() }
    }

    private func observe(
        _ center: NotificationCenter,
        _ name: Notification.Name,
        _ handler: @escaping @MainActor (LockController) -> Void
    ) {
        let token = center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                handler(self.controller)
            }
        }
        observers.append((center, token))
    }
}

/// Runs the lock / unlock actions against the store and session.
@MainActor
final class LockController {
    private let store: SlotStore
    private let settings: SettingsStore
    private let session: SessionState
    private let now: () -> Date

    /// The wallpaper from just before the current lock, for "Restore previous wallpaper".
    private(set) var snapshot: WallpaperSnapshot?

    init(store: SlotStore, settings: SettingsStore, session: SessionState, now: @escaping () -> Date = Date.init) {
        self.store = store
        self.settings = settings
        self.session = session
        self.now = now
    }

    /// Takes a snapshot, applies the lock slot (if any), then marks the session locked.
    func screenLocked() {
        let step = LockDecision.onLock(
            settings: settings.settings.lock,
            isLocked: session.isLocked,
            isFilled: isFilled
        )
        guard case .handle(let change) = step else { return }
        snapshot = store.snapshot()
        if case .slot(let index) = change {
            store.apply(index, reason: .lock)
        }
        session.isLocked = true
    }

    /// Runs the unlock action first, then marks the session unlocked (Schedule relies on this order).
    func screenUnlocked() {
        let date = now()
        let step = LockDecision.onUnlock(
            settings: settings.settings.lock,
            isLocked: session.isLocked,
            hasSnapshot: snapshot != nil,
            isFilled: isFilled,
            scheduledSlot: { [session] in session.scheduledSlot?(date) }
        )
        guard case .handle(let change) = step else { return }
        switch change {
        case .slot(let index):
            store.apply(index, reason: .unlock)
        case .restore:
            if let snapshot { store.restore(snapshot) }
        case nil:
            break
        }
        snapshot = nil
        session.isLocked = false
    }

    private func isFilled(_ index: Int) -> Bool {
        store.slot(index)?.isFilled ?? false
    }
}
