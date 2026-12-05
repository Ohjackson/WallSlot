import XCTest
@testable import WallSlot

final class LockDecisionTests: XCTestCase {
    private let filled: Set<Int> = [1, 2, 5]
    private func isFilled(_ index: Int) -> Bool { filled.contains(index) }

    private func onLock(_ settings: LockSettings, isLocked: Bool = false) -> LockStep {
        LockDecision.onLock(settings: settings, isLocked: isLocked, isFilled: isFilled)
    }

    private func onUnlock(
        _ settings: LockSettings,
        isLocked: Bool = true,
        hasSnapshot: Bool = true,
        scheduled: Int? = nil
    ) -> LockStep {
        LockDecision.onUnlock(
            settings: settings, isLocked: isLocked, hasSnapshot: hasSnapshot, isFilled: isFilled,
            scheduledSlot: { scheduled }
        )
    }

    // MARK: Lock

    func testLockAppliesFilledSlot() {
        XCTAssertEqual(onLock(LockSettings(onLock: .slot(2))), .handle(change: .slot(2)))
    }

    func testLockWithNoneChangesNothing() {
        XCTAssertEqual(onLock(LockSettings(onLock: .none)), .handle(change: nil))
    }

    func testLockWithEmptySlotChangesNothing() {
        XCTAssertEqual(onLock(LockSettings(onLock: .slot(3))), .handle(change: nil))
    }

    func testLockWhenDisabledStillHandlesButChangesNothing() {
        XCTAssertEqual(onLock(LockSettings(enabled: false, onLock: .slot(2))), .handle(change: nil))
    }

    func testDuplicateLockIsIgnored() {
        XCTAssertEqual(onLock(LockSettings(onLock: .slot(2)), isLocked: true), .ignore)
    }

    // MARK: Unlock

    func testUnlockNone() {
        XCTAssertEqual(onUnlock(LockSettings(onUnlock: .none)), .handle(change: nil))
    }

    func testUnlockRestore() {
        XCTAssertEqual(onUnlock(LockSettings(onUnlock: .restore)), .handle(change: .restore))
    }

    func testUnlockRestoreWithoutSnapshotChangesNothing() {
        XCTAssertEqual(onUnlock(LockSettings(onUnlock: .restore), hasSnapshot: false), .handle(change: nil))
    }

    func testUnlockSlot() {
        XCTAssertEqual(onUnlock(LockSettings(onUnlock: .slot(5))), .handle(change: .slot(5)))
    }

    func testUnlockEmptySlotChangesNothing() {
        XCTAssertEqual(onUnlock(LockSettings(onUnlock: .slot(9))), .handle(change: nil))
    }

    func testUnlockFollowsSchedule() {
        XCTAssertEqual(onUnlock(LockSettings(onUnlock: .followSchedule), scheduled: 1), .handle(change: .slot(1)))
    }

    func testUnlockFollowScheduleWithNoAnswerChangesNothing() {
        XCTAssertEqual(onUnlock(LockSettings(onUnlock: .followSchedule), scheduled: nil), .handle(change: nil))
    }

    func testUnlockFollowScheduleToEmptySlotChangesNothing() {
        XCTAssertEqual(onUnlock(LockSettings(onUnlock: .followSchedule), scheduled: 4), .handle(change: nil))
    }

    func testScheduleIsOnlyAskedForFollowSchedule() {
        var calls = 0
        let settingsList = [
            LockSettings(onUnlock: .slot(1)),
            LockSettings(enabled: false, onUnlock: .followSchedule),
            LockSettings(onUnlock: .followSchedule),
        ]
        for settings in settingsList {
            _ = LockDecision.onUnlock(
                settings: settings, isLocked: true, hasSnapshot: true, isFilled: isFilled,
                scheduledSlot: {
                    calls += 1
                    return 2
                }
            )
        }
        XCTAssertEqual(calls, 1)
    }

    func testUnlockWhenDisabledStillHandlesButChangesNothing() {
        for action in [UnlockAction.restore, .slot(1), .followSchedule] {
            XCTAssertEqual(onUnlock(LockSettings(enabled: false, onUnlock: action), scheduled: 1), .handle(change: nil))
        }
    }

    func testDuplicateUnlockIsIgnored() {
        XCTAssertEqual(onUnlock(LockSettings(onUnlock: .slot(1)), isLocked: false), .ignore)
    }
}
