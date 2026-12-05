import AppKit

/// Applies slots on a schedule (time rules or rotation).
/// Keeps one timer armed for the next boundary and re-evaluates on launch, wake, lock changes,
/// system clock and time zone changes, and schedule settings changes.
@MainActor
final class ScheduleEngine {
    private static var shared: ScheduleEngine?

    /// Called once at launch from `AppDelegate`. Sets `session.scheduledSlot`.
    static func start(store: SlotStore, settings: SettingsStore, session: SessionState) {
        guard shared == nil else { return }
        let engine = ScheduleEngine(store: store, settings: settings, session: session, timer: RunLoopScheduleTimer())
        engine.observeSystemEvents()
        engine.reevaluate(.launch)
        shared = engine
    }

    private let store: SlotStore
    private let settings: SettingsStore
    private let session: SessionState
    private let timer: ScheduleTimer
    private let now: () -> Date
    private let calendar: () -> Calendar

    private var lastSchedule: ScheduleSettings
    private var settingsObservation: ObservationToken?
    private var observers: [(center: NotificationCenter, token: NSObjectProtocol)] = []

    init(
        store: SlotStore,
        settings: SettingsStore,
        session: SessionState,
        timer: ScheduleTimer,
        now: @escaping () -> Date = Date.init,
        calendar: @escaping () -> Calendar = { Calendar.autoupdatingCurrent }
    ) {
        self.store = store
        self.settings = settings
        self.session = session
        self.timer = timer
        self.now = now
        self.calendar = calendar
        self.lastSchedule = settings.settings.schedule
        session.scheduledSlot = { [weak self] date in self?.scheduledSlot(at: date) }
    }

    /// The slot the schedule wants at `date` (for Lock's "follow the schedule"): nil when off, paused or empty.
    func scheduledSlot(at date: Date) -> Int? {
        let schedule = settings.settings.schedule
        guard !schedule.paused,
              let plan = ScheduleLogic.plan(for: schedule, filledSlots: filledSlots(), at: date, calendar: calendar()),
              filledSlots().contains(plan.slot) else { return nil }
        return plan.slot
    }

    /// Applies the scheduled slot if the rules in `ScheduleLogic.slotToApply` allow it, then re-arms the timer.
    func reevaluate(_ trigger: ScheduleTrigger) {
        let schedule = settings.settings.schedule
        let date = now()
        let filled = filledSlots()
        let plan = ScheduleLogic.plan(for: schedule, filledSlots: filled, at: date, calendar: calendar())
        let context = ScheduleContext(
            isLocked: session.isLocked,
            lockedAt: session.lockedAt,
            lastManualChange: session.lastManualChange,
            lastApply: session.lastApply,
            currentSlot: store.currentSlot,
            filledSlots: filled
        )
        if let slot = ScheduleLogic.slotToApply(trigger: trigger, plan: plan, paused: schedule.paused, context: context) {
            store.apply(slot, reason: .schedule)
        }
        let next = schedule.paused ? nil : plan?.nextBoundary
        timer.arm(at: next) { [weak self] in self?.reevaluate(.timer) }
    }

    /// Stops the timer and all observers.
    func stop() {
        timer.arm(at: nil) {}
        settingsObservation?.cancel()
        settingsObservation = nil
        for observer in observers { observer.center.removeObserver(observer.token) }
        observers = []
    }

    private func filledSlots() -> Set<Int> {
        Set(store.slots.filter(\.isFilled).map(\.index))
    }

    // MARK: Events

    func observeSystemEvents() {
        // Lock posts this from the main actor right after changing `isLocked`, so handle it synchronously.
        observe(NotificationCenter.default, SessionState.lockDidChange, object: session, queue: nil) { engine in
            engine.reevaluate(engine.session.isLocked ? .lock : .unlock)
        }
        observe(NSWorkspace.shared.notificationCenter, NSWorkspace.didWakeNotification) { engine in
            engine.reevaluate(.wake)
        }
        observe(NotificationCenter.default, .NSSystemClockDidChange) { engine in
            engine.reevaluate(.clockChange)
        }
        observe(NotificationCenter.default, .NSSystemTimeZoneDidChange) { engine in
            NSTimeZone.resetSystemTimeZone()
            engine.reevaluate(.timeZoneChange)
        }
        settingsObservation = observeChanges { [weak self] in
            guard let self else { return }
            let schedule = self.settings.settings.schedule
            guard schedule != self.lastSchedule else { return }
            self.lastSchedule = schedule
            // Outside the observation pass, so only the settings are tracked.
            Task { @MainActor [weak self] in self?.reevaluate(.settingsChanged) }
        }
    }

    private func observe(
        _ center: NotificationCenter,
        _ name: Notification.Name,
        object: AnyObject? = nil,
        queue: OperationQueue? = .main,
        _ handler: @escaping @MainActor (ScheduleEngine) -> Void
    ) {
        let token = center.addObserver(forName: name, object: object, queue: queue) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                handler(self)
            }
        }
        observers.append((center, token))
    }
}

/// One timer for the next schedule boundary. A protocol so tests can fire it by hand.
@MainActor
protocol ScheduleTimer: AnyObject {
    /// Replaces any armed timer. `date == nil` disarms.
    func arm(at date: Date?, _ fire: @escaping @MainActor () -> Void)
}

/// A one-shot `Timer` on the main run loop. Timers can run late after sleep, so the engine also re-arms on wake.
@MainActor
final class RunLoopScheduleTimer: ScheduleTimer {
    private var timer: Timer?

    func arm(at date: Date?, _ fire: @escaping @MainActor () -> Void) {
        timer?.invalidate()
        timer = nil
        guard let date else { return }
        let timer = Timer(fire: date, interval: 0, repeats: false) { _ in
            MainActor.assumeIsolated { fire() }
        }
        timer.tolerance = 1
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }
}
