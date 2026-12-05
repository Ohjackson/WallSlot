import XCTest
@testable import WallSlot

/// A Gregorian calendar in `zone`, and dates written as local wall-clock times in it.
struct TestCalendar {
    let calendar: Calendar

    init(_ zone: String) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: zone)!
        self.calendar = calendar
    }

    /// "2026-03-08 01:30" as a local time. For a repeated time the first occurrence is used.
    func date(_ text: String) -> Date {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        return formatter.date(from: text)!
    }

    func utc(_ text: String) -> Date {
        TestCalendar("UTC").date(text)
    }
}

final class ScheduleTimeRuleTests: XCTestCase {
    private let seoul = TestCalendar("Asia/Seoul")
    private let newYork = TestCalendar("America/New_York")

    private func rule(_ time: String, _ slot: Int, _ weekdays: [Int] = []) -> TimeRule {
        let parsed = TimeRule.parseTime(time)!
        return TimeRule(hour: parsed.hour, minute: parsed.minute, slot: slot, weekdays: weekdays)
    }

    func testActiveRuleIsLatestNotAfterNow() {
        let rules = [rule("18:00", 3), rule("07:00", 1), rule("12:00", 2)]
        let c = seoul
        XCTAssertEqual(ScheduleLogic.activeRule(rules, at: c.date("2026-12-05 13:15"), calendar: c.calendar)?.rule.slot, 2)
        XCTAssertEqual(ScheduleLogic.activeRule(rules, at: c.date("2026-12-05 13:15"), calendar: c.calendar)?.start, c.date("2026-12-05 12:00"))
        // Exactly at a rule's time, that rule is active.
        XCTAssertEqual(ScheduleLogic.activeRule(rules, at: c.date("2026-12-05 18:00"), calendar: c.calendar)?.rule.slot, 3)
        XCTAssertEqual(ScheduleLogic.activeRule(rules, at: c.date("2026-12-05 17:59"), calendar: c.calendar)?.rule.slot, 2)
    }

    func testNextBoundaryIsStrictlyAfterNow() {
        let rules = [rule("18:00", 3), rule("07:00", 1)]
        let c = seoul
        let atSix = ScheduleLogic.nextRuleBoundary(rules, after: c.date("2026-12-05 18:00"), calendar: c.calendar)
        XCTAssertEqual(atSix?.date, c.date("2026-12-06 07:00"))
        XCTAssertEqual(atSix?.rule.slot, 1)
        let noon = ScheduleLogic.nextRuleBoundary(rules, after: c.date("2026-12-05 12:00"), calendar: c.calendar)
        XCTAssertEqual(noon?.date, c.date("2026-12-05 18:00"))
        XCTAssertEqual(noon?.rule.slot, 3)
    }

    func testRulesCarryOverPastMidnight() {
        let rules = [rule("07:00", 1), rule("22:00", 2)]
        let c = seoul
        let early = ScheduleLogic.activeRule(rules, at: c.date("2026-12-06 03:00"), calendar: c.calendar)
        XCTAssertEqual(early?.rule.slot, 2)
        XCTAssertEqual(early?.start, c.date("2026-12-05 22:00"))
        XCTAssertEqual(ScheduleLogic.nextRuleBoundary(rules, after: c.date("2026-12-06 03:00"), calendar: c.calendar)?.date,
                       c.date("2026-12-06 07:00"))
        XCTAssertEqual(ScheduleLogic.nextRuleBoundary(rules, after: c.date("2026-12-05 23:00"), calendar: c.calendar)?.date,
                       c.date("2026-12-06 07:00"))
    }

    func testSingleRuleIsActiveAllDay() {
        let rules = [rule("09:00", 4)]
        let c = seoul
        let plan = ScheduleLogic.activeRule(rules, at: c.date("2026-12-05 08:00"), calendar: c.calendar)
        XCTAssertEqual(plan?.rule.slot, 4)
        XCTAssertEqual(plan?.start, c.date("2026-12-04 09:00"))
    }

    func testWeekdayFilters() {
        // Calendar weekdays: 1 = Sunday … 7 = Saturday. 2026-12-05 is a Saturday.
        let c = seoul
        XCTAssertEqual(c.calendar.component(.weekday, from: c.date("2026-12-05 12:00")), 7)
        let rules = [rule("08:00", 1, [2, 3, 4, 5, 6]), rule("10:00", 2, [1, 7])]

        let saturdayMorning = ScheduleLogic.activeRule(rules, at: c.date("2026-12-05 09:00"), calendar: c.calendar)
        XCTAssertEqual(saturdayMorning?.rule.slot, 1, "Friday's weekday rule is still active")
        XCTAssertEqual(saturdayMorning?.start, c.date("2026-12-04 08:00"))
        XCTAssertEqual(ScheduleLogic.nextRuleBoundary(rules, after: c.date("2026-12-05 09:00"), calendar: c.calendar)?.date,
                       c.date("2026-12-05 10:00"))

        XCTAssertEqual(ScheduleLogic.activeRule(rules, at: c.date("2026-12-06 09:00"), calendar: c.calendar)?.rule.slot, 2)
        // Sunday 10:00 is the weekend rule; the next boundary skips to Monday 08:00.
        let sunday = ScheduleLogic.nextRuleBoundary(rules, after: c.date("2026-12-06 10:00"), calendar: c.calendar)
        XCTAssertEqual(sunday?.date, c.date("2026-12-07 08:00"))
        XCTAssertEqual(sunday?.rule.slot, 1)
        XCTAssertEqual(ScheduleLogic.activeRule(rules, at: c.date("2026-12-07 07:00"), calendar: c.calendar)?.rule.slot, 2)
    }

    func testWeeklyRuleLooksBackAndAheadAWeek() {
        // Only on Wednesdays (weekday 4). 2026-12-02 is a Wednesday.
        let rules = [rule("12:00", 6, [4])]
        let c = seoul
        let tuesday = ScheduleLogic.activeRule(rules, at: c.date("2026-12-08 11:00"), calendar: c.calendar)
        XCTAssertEqual(tuesday?.start, c.date("2026-12-02 12:00"))
        XCTAssertEqual(ScheduleLogic.nextRuleBoundary(rules, after: c.date("2026-12-02 12:00"), calendar: c.calendar)?.date,
                       c.date("2026-12-09 12:00"))
    }

    func testSameTimeLaterRuleWins() {
        let rules = [rule("08:00", 1), rule("08:00", 2)]
        let c = seoul
        XCTAssertEqual(ScheduleLogic.activeRule(rules, at: c.date("2026-12-05 09:00"), calendar: c.calendar)?.rule.slot, 2)
        XCTAssertEqual(ScheduleLogic.nextRuleBoundary(rules, after: c.date("2026-12-05 07:00"), calendar: c.calendar)?.rule.slot, 2)
    }

    func testNoRules() {
        XCTAssertNil(ScheduleLogic.activeRule([], at: Date(), calendar: seoul.calendar))
        XCTAssertNil(ScheduleLogic.nextRuleBoundary([], after: Date(), calendar: seoul.calendar))
    }

    // MARK: DST (America/New_York)

    func testSpringForwardDayIs23Hours() {
        // 2026-03-08: 02:00 EST jumps to 03:00 EDT.
        let c = newYork
        let rules = [rule("08:00", 1)]
        let next = ScheduleLogic.nextRuleBoundary(rules, after: c.date("2026-03-07 08:00"), calendar: c.calendar)
        XCTAssertEqual(next?.date, c.utc("2026-03-08 12:00"), "08:00 EDT")
        XCTAssertEqual(next!.date.timeIntervalSince(c.date("2026-03-07 08:00")), 23 * 3600)
    }

    func testSpringForwardSkippedTimeFiresAtNextExistingTime() {
        let c = newYork
        let rules = [rule("20:00", 1), rule("02:30", 2)]
        let next = ScheduleLogic.nextRuleBoundary(rules, after: c.date("2026-03-08 01:59"), calendar: c.calendar)
        XCTAssertEqual(next?.rule.slot, 2)
        XCTAssertEqual(next?.date, c.utc("2026-03-08 07:00"), "03:00 EDT")
        XCTAssertEqual(ScheduleLogic.activeRule(rules, at: c.utc("2026-03-08 06:59"), calendar: c.calendar)?.rule.slot, 1)
        XCTAssertEqual(ScheduleLogic.activeRule(rules, at: c.utc("2026-03-08 07:00"), calendar: c.calendar)?.rule.slot, 2)
        // The day after, 02:30 exists again.
        XCTAssertEqual(ScheduleLogic.nextRuleBoundary(rules, after: c.date("2026-03-08 21:00"), calendar: c.calendar)?.date,
                       c.utc("2026-03-09 06:30"))
    }

    func testFallBackDayIs25Hours() {
        // 2026-11-01: 02:00 EDT falls back to 01:00 EST.
        let c = newYork
        let rules = [rule("08:00", 1)]
        let next = ScheduleLogic.nextRuleBoundary(rules, after: c.date("2026-10-31 08:00"), calendar: c.calendar)
        XCTAssertEqual(next?.date, c.utc("2026-11-01 13:00"), "08:00 EST")
        XCTAssertEqual(next!.date.timeIntervalSince(c.date("2026-10-31 08:00")), 25 * 3600)
    }

    func testFallBackRepeatedTimeFiresOnce() {
        let c = newYork
        let rules = [rule("00:30", 1), rule("01:30", 2), rule("03:00", 3)]
        // 01:30 happens twice; the rule fires at the first one (05:30 UTC) only.
        let next = ScheduleLogic.nextRuleBoundary(rules, after: c.utc("2026-11-01 05:00"), calendar: c.calendar)
        XCTAssertEqual(next?.date, c.utc("2026-11-01 05:30"))
        XCTAssertEqual(next?.rule.slot, 2)
        // During the second 01:30 (06:30 UTC, EST) the rule stays active and the next boundary is 03:00 EST.
        let second = ScheduleLogic.activeRule(rules, at: c.utc("2026-11-01 06:30"), calendar: c.calendar)
        XCTAssertEqual(second?.rule.slot, 2)
        XCTAssertEqual(second?.start, c.utc("2026-11-01 05:30"))
        XCTAssertEqual(ScheduleLogic.nextRuleBoundary(rules, after: c.utc("2026-11-01 06:30"), calendar: c.calendar)?.date,
                       c.utc("2026-11-01 08:00"))
    }

    func testTimeRulesPlan() {
        var settings = ScheduleSettings()
        settings.mode = .timeRules
        settings.rules = [rule("07:00", 1), rule("18:00", 3)]
        let c = seoul
        let plan = ScheduleLogic.plan(for: settings, filledSlots: nil, at: c.date("2026-12-05 12:00"), calendar: c.calendar)
        XCTAssertEqual(plan, SchedulePlan(slot: 1, periodStart: c.date("2026-12-05 07:00"),
                                          nextBoundary: c.date("2026-12-05 18:00"), nextSlot: 3))
        settings.mode = .off
        XCTAssertNil(ScheduleLogic.plan(for: settings, filledSlots: nil, at: c.date("2026-12-05 12:00"), calendar: c.calendar))
    }
}

final class ScheduleRotationTests: XCTestCase {
    private let seoul = TestCalendar("Asia/Seoul")

    private func rotationSettings(_ slots: [Int], every minutes: Int = 30, shuffle: Bool = false) -> ScheduleSettings {
        var settings = ScheduleSettings()
        settings.mode = .rotation
        settings.rotation = RotationSettings(intervalMinutes: minutes, slots: slots, shuffle: shuffle)
        return settings
    }

    func testBoundariesAlignToLocalClock() {
        let c = seoul
        let period = ScheduleLogic.rotationPeriod(intervalMinutes: 30, at: c.date("2026-12-05 10:47"), calendar: c.calendar)
        XCTAssertEqual(period.start, c.date("2026-12-05 10:30"))
        XCTAssertEqual(period.end, c.date("2026-12-05 11:00"))
        let hourly = ScheduleLogic.rotationPeriod(intervalMinutes: 120, at: c.date("2026-12-05 10:47"), calendar: c.calendar)
        XCTAssertEqual(hourly.start, c.date("2026-12-05 10:00"))
        XCTAssertEqual(hourly.end, c.date("2026-12-05 12:00"))
        // Exactly on a boundary, the new period has started.
        let onBoundary = ScheduleLogic.rotationPeriod(intervalMinutes: 30, at: c.date("2026-12-05 11:00"), calendar: c.calendar)
        XCTAssertEqual(onBoundary.start, c.date("2026-12-05 11:00"))
        XCTAssertEqual(onBoundary.index, period.index + 1)
    }

    func testInOrderCyclesThroughSlots() {
        let c = seoul
        let settings = rotationSettings([2, 5, 7])
        var date = c.date("2026-12-05 09:00")
        var seen: [Int] = []
        for _ in 0..<7 {
            let plan = ScheduleLogic.plan(for: settings, filledSlots: nil, at: date, calendar: c.calendar)!
            XCTAssertEqual(plan.nextBoundary.timeIntervalSince(plan.periodStart), 30 * 60)
            seen.append(plan.slot)
            XCTAssertEqual(ScheduleLogic.plan(for: settings, filledSlots: nil, at: plan.nextBoundary, calendar: c.calendar)?.slot,
                           plan.nextSlot)
            date = plan.nextBoundary
        }
        // Wherever it starts, it follows 2 → 5 → 7 → 2.
        let order = [2, 5, 7]
        for (a, b) in zip(seen, seen.dropFirst()) {
            XCTAssertEqual(order[(order.firstIndex(of: a)! + 1) % 3], b)
        }
    }

    func testRotationSlotByIndex() {
        XCTAssertEqual((0..<6).map { ScheduleLogic.rotationSlot([1, 3, 4], shuffle: false, index: $0) }, [1, 3, 4, 1, 3, 4])
        XCTAssertEqual(ScheduleLogic.rotationSlot([1, 3, 4], shuffle: false, index: -1), 4)
        XCTAssertNil(ScheduleLogic.rotationSlot([], shuffle: true, index: 3))
        XCTAssertEqual(ScheduleLogic.rotationSlot([8], shuffle: true, index: 3), 8)
        XCTAssertEqual((0..<4).map { ScheduleLogic.rotationSlot([1, 2], shuffle: true, index: $0) }, [1, 2, 1, 2])
    }

    func testShuffleVisitsEverySlotOncePerPassWithoutRepeats() {
        let slots = [1, 2, 3, 4, 5, 6]
        var sequence: [Int] = []
        var passes: Set<[Int]> = []
        for cycle in 0..<50 {
            let pass = (0..<slots.count).map { ScheduleLogic.rotationSlot(slots, shuffle: true, index: cycle * slots.count + $0)! }
            XCTAssertEqual(pass.sorted(), slots, "each pass shows every slot once")
            passes.insert(pass)
            sequence += pass
        }
        for (a, b) in zip(sequence, sequence.dropFirst()) {
            XCTAssertNotEqual(a, b, "no slot twice in a row")
        }
        XCTAssertGreaterThan(passes.count, 10, "passes are shuffled differently")
        // Repeatable: the same period always gives the same slot.
        XCTAssertEqual(ScheduleLogic.rotationSlot(slots, shuffle: true, index: 12345),
                       ScheduleLogic.rotationSlot(slots, shuffle: true, index: 12345))
    }

    func testThreeSlotShuffleHasNoRepeats() {
        let sequence = (0..<300).map { ScheduleLogic.rotationSlot([1, 2, 3], shuffle: true, index: $0)! }
        for (a, b) in zip(sequence, sequence.dropFirst()) { XCTAssertNotEqual(a, b) }
    }

    func testRotationSkipsEmptySlots() {
        let c = seoul
        let settings = rotationSettings([1, 2, 3])
        let date = c.date("2026-12-05 09:00")
        for step in 0..<6 {
            let at = date.addingTimeInterval(Double(step) * 30 * 60)
            XCTAssertTrue([1, 3].contains(ScheduleLogic.plan(for: settings, filledSlots: [1, 3, 9], at: at, calendar: c.calendar)!.slot))
        }
        XCTAssertNil(ScheduleLogic.plan(for: settings, filledSlots: [9], at: date, calendar: c.calendar))
        XCTAssertNil(ScheduleLogic.plan(for: rotationSettings([]), filledSlots: nil, at: date, calendar: c.calendar))
    }

    func testRotationPeriodsKeepLengthAcrossDST() {
        let c = TestCalendar("America/New_York")
        // Spring forward and fall back: every period is still exactly 60 minutes of real time.
        for start in [c.utc("2026-03-08 05:10"), c.utc("2026-11-01 04:10")] {
            var date = start
            for _ in 0..<5 {
                let period = ScheduleLogic.rotationPeriod(intervalMinutes: 60, at: date, calendar: c.calendar)
                XCTAssertEqual(period.end.timeIntervalSince(period.start), 3600)
                XCTAssertGreaterThan(period.end, date)
                date = period.end
            }
        }
    }
}

final class ScheduleStatusTextTests: XCTestCase {
    private let c = TestCalendar("Asia/Seoul")

    func testStatusLines() {
        let now = c.date("2026-12-05 12:00")
        var settings = ScheduleSettings()
        XCTAssertEqual(ScheduleLogic.statusText(settings: settings, plan: nil, now: now, calendar: c.calendar), "Off")

        settings.mode = .timeRules
        XCTAssertEqual(ScheduleLogic.statusText(settings: settings, plan: nil, now: now, calendar: c.calendar),
                       "Time rules · no rules yet")

        settings.rules = [TimeRule(hour: 18, minute: 0, slot: 3), TimeRule(hour: 7, minute: 0, slot: 1)]
        var plan = ScheduleLogic.plan(for: settings, filledSlots: nil, at: now, calendar: c.calendar)
        XCTAssertEqual(ScheduleLogic.statusText(settings: settings, plan: plan, now: now, calendar: c.calendar),
                       "Time rules · today 18:00 → 3")
        let evening = c.date("2026-12-05 19:00")
        plan = ScheduleLogic.plan(for: settings, filledSlots: nil, at: evening, calendar: c.calendar)
        XCTAssertEqual(ScheduleLogic.statusText(settings: settings, plan: plan, now: evening, calendar: c.calendar),
                       "Time rules · tomorrow 07:00 → 1")

        settings.paused = true
        XCTAssertEqual(ScheduleLogic.statusText(settings: settings, plan: plan, now: evening, calendar: c.calendar),
                       "Time rules · paused")

        settings.paused = false
        settings.mode = .rotation
        XCTAssertEqual(ScheduleLogic.statusText(settings: settings, plan: nil, now: now, calendar: c.calendar),
                       "Rotation · no slots chosen")
        settings.rotation = RotationSettings(intervalMinutes: 30, slots: [4], shuffle: false)
        plan = ScheduleLogic.plan(for: settings, filledSlots: nil, at: c.date("2026-12-05 12:10"), calendar: c.calendar)
        XCTAssertEqual(ScheduleLogic.statusText(settings: settings, plan: plan, now: now, calendar: c.calendar),
                       "Rotation · today 12:30 → 4")
    }

    func testBoundaryTextFurtherOutShowsWeekday() {
        let now = c.date("2026-12-05 12:00") // Saturday
        XCTAssertEqual(
            ScheduleLogic.boundaryText(c.date("2026-12-07 08:00"), now: now, calendar: c.calendar, locale: Locale(identifier: "en_US_POSIX")),
            "Mon 08:00"
        )
        XCTAssertEqual(
            ScheduleLogic.boundaryText(c.date("2026-12-07 08:00"), now: now, calendar: c.calendar, locale: Locale(identifier: "ko_KR")),
            "월 08:00"
        )
    }
}
