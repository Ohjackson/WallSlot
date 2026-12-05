import XCTest
@testable import WallSlot

/// `ScheduleLogic.slotToApply`: when the schedule may change the wallpaper.
final class ScheduleDecisionTests: XCTestCase {
    private let boundary = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private var plan: SchedulePlan {
        SchedulePlan(slot: 3, periodStart: boundary, nextBoundary: boundary + 3600, nextSlot: 4)
    }
    private var context: ScheduleContext {
        ScheduleContext(currentSlot: 1, filledSlots: [1, 2, 3, 4])
    }

    private func decide(_ trigger: ScheduleTrigger = .timer, plan: SchedulePlan? = nil, paused: Bool = false,
                        _ change: (inout ScheduleContext) -> Void = { _ in }) -> Int? {
        var context = context
        change(&context)
        return ScheduleLogic.slotToApply(trigger: trigger, plan: plan ?? self.plan, paused: paused, context: context)
    }

    func testAppliesScheduledSlot() {
        XCTAssertEqual(decide(), 3)
        XCTAssertEqual(decide(.launch), 3)
        XCTAssertEqual(decide(.wake), 3)
        XCTAssertEqual(decide(.settingsChanged), 3)
    }

    func testNothingWithoutPlanOrWhenPaused() {
        XCTAssertNil(ScheduleLogic.slotToApply(trigger: .timer, plan: nil, paused: false, context: context))
        XCTAssertNil(decide(paused: true))
    }

    func testSkipsCurrentAndEmptySlots() {
        XCTAssertNil(decide { $0.currentSlot = 3 })
        XCTAssertNil(decide { $0.filledSlots = [1, 2] })
    }

    func testLockedNeverApplies() {
        for trigger in [ScheduleTrigger.launch, .timer, .wake, .clockChange, .timeZoneChange, .settingsChanged, .lock, .unlock] {
            XCTAssertNil(decide(trigger) { $0.isLocked = true; $0.lockedAt = self.boundary - 600 }, "\(trigger)")
        }
    }

    func testManualChangeAfterBoundaryHoldsUntilNextBoundary() {
        XCTAssertNil(decide { $0.lastManualChange = self.boundary + 60 })
        XCTAssertNil(decide { $0.lastManualChange = self.boundary })
        // A manual change before the latest boundary no longer holds.
        XCTAssertEqual(decide { $0.lastManualChange = self.boundary - 60 }, 3)
        // At the next boundary the plan has a later period start, so the hold ends.
        let nextPlan = SchedulePlan(slot: 4, periodStart: boundary + 3600, nextBoundary: boundary + 7200, nextSlot: 3)
        XCTAssertEqual(decide(plan: nextPlan) { $0.lastManualChange = self.boundary + 60 }, 4)
    }

    func testLockOrUnlockChangeAfterBoundaryWins() {
        XCTAssertNil(decide { $0.lastApply = AppliedChange(slot: 2, reason: .unlock, date: self.boundary + 60) })
        XCTAssertNil(decide { $0.lastApply = AppliedChange(slot: 2, reason: .lock, date: self.boundary + 60) })
        XCTAssertEqual(decide { $0.lastApply = AppliedChange(slot: 2, reason: .schedule, date: self.boundary + 60) }, 3)
        XCTAssertEqual(decide { $0.lastApply = AppliedChange(slot: 2, reason: .lock, date: self.boundary - 60) }, 3)
    }

    // MARK: Unlock order

    func testUnlockCatchesUpWhenBoundaryPassedWhileLocked() {
        let applied = decide(.unlock) {
            $0.lockedAt = self.boundary - 600
            $0.lastApply = AppliedChange(slot: 2, reason: .lock, date: self.boundary - 601)
        }
        XCTAssertEqual(applied, 3)
    }

    func testUnlockDoesNothingWhenNoBoundaryPassedWhileLocked() {
        let applied = decide(.unlock) {
            $0.lockedAt = self.boundary + 600
            $0.lastApply = AppliedChange(slot: 2, reason: .lock, date: self.boundary + 599)
        }
        XCTAssertNil(applied)
        // Even with nothing applied at lock time.
        XCTAssertNil(decide(.unlock) { $0.lockedAt = self.boundary + 600 })
    }

    func testUnlockDoesNothingWhenLockAppliedForThisUnlock() {
        let applied = decide(.unlock) {
            $0.lockedAt = self.boundary - 600
            $0.lastApply = AppliedChange(slot: nil, reason: .unlock, date: self.boundary + 900)
        }
        XCTAssertNil(applied)
    }

    func testUnlockIgnoresAnUnlockChangeFromAnEarlierLock() {
        let applied = decide(.unlock) {
            $0.lockedAt = self.boundary - 600
            $0.lastApply = AppliedChange(slot: 2, reason: .unlock, date: self.boundary - 5000)
        }
        XCTAssertEqual(applied, 3)
    }

    func testUnlockWithoutLockDateDoesNothing() {
        XCTAssertNil(decide(.unlock))
    }
}
