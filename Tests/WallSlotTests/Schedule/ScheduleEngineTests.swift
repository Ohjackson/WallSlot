import XCTest
@testable import WallSlot

/// A timer the test fires by hand.
@MainActor
final class FakeScheduleTimer: ScheduleTimer {
    private(set) var armedAt: Date?
    private var fire: (@MainActor () -> Void)?

    func arm(at date: Date?, _ fire: @escaping @MainActor () -> Void) {
        armedAt = date
        self.fire = date == nil ? nil : fire
    }

    func fireNow() {
        let fire = fire
        armedAt = nil
        self.fire = nil
        fire?()
    }
}

/// A settable clock shared by the engine and the slot store.
final class TestClock {
    var now: Date
    init(_ now: Date) { self.now = now }
}

@MainActor
final class ScheduleEngineTests: XCTestCase {
    private var dir: URL!
    private var wallpaper: FakeWallpaper!
    private var session: SessionState!
    private var clock: TestClock!
    private var store: SlotStore!
    private var settings: SettingsStore!
    private var timer: FakeScheduleTimer!
    private var engine: ScheduleEngine?
    private let utc = TestCalendar("UTC")

    override func setUp() async throws {
        dir = try makeTempDirectory(self)
        wallpaper = FakeWallpaper()
        session = SessionState()
        clock = TestClock(utc.date("2026-12-05 12:00"))
        let clock = clock!
        store = SlotStore(directory: dir, wallpaper: wallpaper, session: session, now: { clock.now })
        for index in 1...4 {
            try store.setImage(try makeImage(in: dir, name: "\(index).png"), for: index)
        }
        settings = SettingsStore(directory: dir)
        timer = FakeScheduleTimer()
    }

    override func tearDown() async throws {
        engine?.stop()
        engine = nil
    }

    private func makeEngine(observing: Bool = false) -> ScheduleEngine {
        let clock = clock!
        let calendar = utc.calendar
        let engine = ScheduleEngine(store: store, settings: settings, session: session, timer: timer,
                                    now: { clock.now }, calendar: { calendar })
        if observing { engine.observeSystemEvents() }
        self.engine = engine
        return engine
    }

    private func useTimeRules() {
        settings.settings.schedule.mode = .timeRules
        settings.settings.schedule.rules = [
            TimeRule(hour: 7, minute: 0, slot: 1),
            TimeRule(hour: 18, minute: 0, slot: 2),
        ]
    }

    func testLaunchAppliesActiveRuleAndArmsNextBoundary() {
        useTimeRules()
        makeEngine().reevaluate(.launch)
        XCTAssertEqual(store.currentSlot, 1)
        XCTAssertEqual(session.lastApply?.reason, .schedule)
        XCTAssertEqual(timer.armedAt, utc.date("2026-12-05 18:00"))
    }

    func testTimerAppliesNextSlotAndRearms() {
        useTimeRules()
        makeEngine().reevaluate(.launch)
        clock.now = utc.date("2026-12-05 18:00")
        timer.fireNow()
        XCTAssertEqual(store.currentSlot, 2)
        XCTAssertEqual(timer.armedAt, utc.date("2026-12-06 07:00"))
    }

    func testOffDoesNothingAndArmsNoTimer() {
        makeEngine().reevaluate(.launch)
        XCTAssertNil(store.currentSlot)
        XCTAssertEqual(wallpaper.setCount, 0)
        XCTAssertNil(timer.armedAt)
    }

    func testPausedDoesNothingAndArmsNoTimer() {
        useTimeRules()
        settings.settings.schedule.paused = true
        let engine = makeEngine()
        engine.reevaluate(.launch)
        XCTAssertNil(store.currentSlot)
        XCTAssertNil(timer.armedAt)
        XCTAssertNil(engine.scheduledSlot(at: clock.now))
    }

    func testManualChangePausesUntilNextBoundary() {
        useTimeRules()
        let engine = makeEngine()
        engine.reevaluate(.launch)
        clock.now = utc.date("2026-12-05 09:00")
        store.apply(4, reason: .manual)
        engine.reevaluate(.wake)
        XCTAssertEqual(store.currentSlot, 4, "manual change holds")
        clock.now = utc.date("2026-12-05 18:00")
        timer.fireNow()
        XCTAssertEqual(store.currentSlot, 2, "next boundary takes over")
    }

    func testEmptySlotIsSkipped() {
        settings.settings.schedule.mode = .timeRules
        settings.settings.schedule.rules = [TimeRule(hour: 7, minute: 0, slot: 8)]
        makeEngine().reevaluate(.launch)
        XCTAssertNil(store.currentSlot)
        XCTAssertEqual(wallpaper.setCount, 0)
        XCTAssertEqual(timer.armedAt, utc.date("2026-12-06 07:00"))
    }

    func testScheduledSlotIsProvidedToLock() {
        useTimeRules()
        _ = makeEngine()
        XCTAssertEqual(session.scheduledSlot?(utc.date("2026-12-05 20:00")), 2)
        XCTAssertEqual(session.scheduledSlot?(utc.date("2026-12-05 08:00")), 1)
        settings.settings.schedule.mode = .off
        XCTAssertNil(session.scheduledSlot?(utc.date("2026-12-05 08:00")))
    }

    func testSettingsChangeReevaluates() async throws {
        useTimeRules()
        makeEngine(observing: true).reevaluate(.launch)
        XCTAssertEqual(store.currentSlot, 1)
        settings.settings.schedule.rules.append(TimeRule(hour: 10, minute: 0, slot: 3))
        try await waitUntil { self.store.currentSlot == 3 }
        XCTAssertEqual(timer.armedAt, utc.date("2026-12-05 18:00"))
    }

    // MARK: Lock / unlock (lockedAt comes from the real clock, so these use real-time-based dates)

    /// Rotation of slots 1 and 2 every 12 hours, the clock at the real now, and a lock that applied slot 3.
    private func lockWithRotation() -> (lockedAt: Date, periodEnd: Date) {
        settings.settings.schedule.mode = .rotation
        settings.settings.schedule.rotation = RotationSettings(intervalMinutes: 720, slots: [1, 2])
        clock.now = Date()
        makeEngine(observing: true).reevaluate(.launch)
        XCTAssertNotNil(store.currentSlot)
        store.apply(3, reason: .lock)
        session.isLocked = true
        let lockedAt = session.lockedAt!
        let period = ScheduleLogic.rotationPeriod(intervalMinutes: 720, at: lockedAt, calendar: utc.calendar)
        return (lockedAt, period.end)
    }

    func testLockedTimerDoesNotApplyAndUnlockCatchesUp() {
        let (_, periodEnd) = lockWithRotation()
        clock.now = periodEnd
        timer.fireNow()
        XCTAssertEqual(store.currentSlot, 3, "never applies while locked")
        XCTAssertEqual(timer.armedAt, periodEnd + 720 * 60, "still re-armed while locked")

        clock.now = periodEnd + 60
        session.isLocked = false
        let expected = ScheduleLogic.plan(for: settings.settings.schedule, filledSlots: [1, 2, 3, 4],
                                          at: clock.now, calendar: utc.calendar)!.slot
        XCTAssertEqual(store.currentSlot, expected, "boundary passed while locked: catch up")
        XCTAssertEqual(session.lastApply?.reason, .schedule)
    }

    func testUnlockWithoutBoundaryDoesNothing() throws {
        let (lockedAt, periodEnd) = lockWithRotation()
        try XCTSkipIf(periodEnd.timeIntervalSince(lockedAt) < 5, "too close to a rotation boundary")
        clock.now = lockedAt + 1
        session.isLocked = false
        XCTAssertEqual(store.currentSlot, 3)
        XCTAssertEqual(session.lastApply?.reason, .lock)
    }

    func testUnlockDoesNothingWhenLockAppliedOnUnlock() {
        let (_, periodEnd) = lockWithRotation()
        clock.now = periodEnd + 60
        let scheduled = ScheduleLogic.plan(for: settings.settings.schedule, filledSlots: [1, 2, 3, 4],
                                           at: clock.now, calendar: utc.calendar)!.slot
        let other = scheduled == 1 ? 2 : 1
        store.apply(other, reason: .unlock) // Lock's unlock action runs first …
        session.isLocked = false            // … then it clears isLocked.
        XCTAssertEqual(store.currentSlot, other)
        XCTAssertEqual(session.lastApply?.reason, .unlock)
    }

    private func waitUntil(_ condition: @MainActor () -> Bool) async throws {
        for _ in 0..<100 where !condition() {
            try await Task.sleep(for: .milliseconds(10))
        }
        XCTAssertTrue(condition())
    }
}
