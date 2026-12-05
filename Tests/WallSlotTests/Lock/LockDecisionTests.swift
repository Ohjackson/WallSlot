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
        hasSnapshot: Bool = true
    ) -> LockStep {
        LockDecision.onUnlock(settings: settings, isLocked: isLocked, hasSnapshot: hasSnapshot, isFilled: isFilled)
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

    func testUnlockWhenDisabledStillHandlesButChangesNothing() {
        for action in [UnlockAction.restore, .slot(1)] {
            XCTAssertEqual(onUnlock(LockSettings(enabled: false, onUnlock: action)), .handle(change: nil))
        }
    }

    func testDuplicateUnlockIsIgnored() {
        XCTAssertEqual(onUnlock(LockSettings(onUnlock: .slot(1)), isLocked: false), .ignore)
    }
}
