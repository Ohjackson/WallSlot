import Foundation

/// What the schedule wants around one moment.
struct SchedulePlan: Equatable, Sendable {
    /// The slot the schedule wants now.
    var slot: Int
    /// The latest boundary at or before the moment (when `slot` became active).
    var periodStart: Date
    /// The first boundary after the moment.
    var nextBoundary: Date
    /// The slot that becomes active at `nextBoundary`.
    var nextSlot: Int
}

/// Why the engine is re-evaluating.
enum ScheduleTrigger: Sendable {
    case launch, timer, wake, clockChange, timeZoneChange, settingsChanged, lock, unlock
}

/// The runtime state a decision depends on (read from `SessionState` and `SlotStore`).
struct ScheduleContext: Sendable {
    var isLocked = false
    var lockedAt: Date?
    var lastManualChange: Date?
    var lastApply: AppliedChange?
    var currentSlot: Int?
    var filledSlots: Set<Int> = []
}

/// Pure schedule logic. Dates, calendars and time zones are passed in, so it can be tested for any moment.
/// Wall-clock steps use `Calendar` date math, so days that are 23 or 25 hours long (DST) work.
enum ScheduleLogic {
    // MARK: Time rules

    /// The rule that is active at `date`: the one whose most recent firing is the latest one not after `date`,
    /// honoring weekdays and carrying over from earlier days (e.g. a 22:00 rule is still active at 03:00).
    /// When two rules fire at the same moment, the later one in the list wins.
    static func activeRule(_ rules: [TimeRule], at date: Date, calendar: Calendar) -> (rule: TimeRule, start: Date)? {
        // A rule fires at least once a week, so looking back 7 days (plus today) always finds one.
        let best = firings(of: rules, dayOffsets: -7...0, around: date, calendar: calendar)
            .filter { $0.date <= date }
            .max { ($0.date, $0.index) < ($1.date, $1.index) }
        return best.map { (rules[$0.index], $0.date) }
    }

    /// The first rule firing strictly after `date`, or nil when there are no rules.
    static func nextRuleBoundary(_ rules: [TimeRule], after date: Date, calendar: Calendar) -> (rule: TimeRule, date: Date)? {
        let best = firings(of: rules, dayOffsets: 0...8, around: date, calendar: calendar)
            .filter { $0.date > date }
            .min { $0.date != $1.date ? $0.date < $1.date : $0.index > $1.index }
        return best.map { (rules[$0.index], $0.date) }
    }

    /// When `rule` fires on the day that contains `day`, or nil if it does not fire that day.
    /// A time skipped by DST (e.g. 02:30 on a spring-forward day) fires at the next existing time;
    /// a time that occurs twice (fall-back day) fires at the first one.
    static func firing(of rule: TimeRule, onDayOf day: Date, calendar: Calendar) -> Date? {
        let start = calendar.startOfDay(for: day)
        guard rule.applies(onWeekday: calendar.component(.weekday, from: start)) else { return nil }
        return calendar.date(
            bySettingHour: rule.hour, minute: rule.minute, second: 0, of: start,
            matchingPolicy: .nextTime, repeatedTimePolicy: .first, direction: .forward
        )
    }

    private static func firings(
        of rules: [TimeRule], dayOffsets: ClosedRange<Int>, around date: Date, calendar: Calendar
    ) -> [(date: Date, index: Int)] {
        guard !rules.isEmpty else { return [] }
        let today = calendar.startOfDay(for: date)
        var result: [(date: Date, index: Int)] = []
        for offset in dayOffsets {
            guard let day = calendar.date(byAdding: .day, value: offset, to: today) else { continue }
            for (index, rule) in rules.enumerated() {
                if let fire = firing(of: rule, onDayOf: day, calendar: calendar) {
                    result.append((fire, index))
                }
            }
        }
        return result
    }

    // MARK: Rotation

    /// Rotation periods are counted in elapsed minutes from local midnight, 1 January 2001,
    /// so a period always lasts exactly N minutes, even across a DST change.
    static func rotationAnchor(calendar: Calendar) -> Date {
        calendar.date(from: DateComponents(year: 2001, month: 1, day: 1)) ?? Date(timeIntervalSinceReferenceDate: 0)
    }

    /// The rotation period that contains `date`: its number, start and end (the next boundary).
    static func rotationPeriod(intervalMinutes: Int, at date: Date, calendar: Calendar) -> (index: Int, start: Date, end: Date) {
        let length = TimeInterval(RotationSettings.clampedInterval(intervalMinutes) * 60)
        let anchor = rotationAnchor(calendar: calendar)
        let index = Int((date.timeIntervalSince(anchor) / length).rounded(.down))
        let start = anchor.addingTimeInterval(Double(index) * length)
        return (index, start, start.addingTimeInterval(length))
    }

    /// The slot for rotation period `index`. In order: slots[0], slots[1], … repeating.
    /// Shuffled: each pass through the slots is a different (but repeatable) order,
    /// and a pass never starts with the slot the previous pass ended on.
    static func rotationSlot(_ slots: [Int], shuffle: Bool, index: Int) -> Int? {
        guard !slots.isEmpty else { return nil }
        let count = slots.count
        let cycle = Int((Double(index) / Double(count)).rounded(.down))
        let position = index - cycle * count
        // With one or two slots, the only order without back-to-back repeats is the plain one.
        guard shuffle, count >= 3 else { return slots[position] }
        return shuffledPass(slots, cycle: cycle)[position]
    }

    /// The order of the slots for one pass of a shuffled rotation.
    static func shuffledPass(_ slots: [Int], cycle: Int) -> [Int] {
        var order = seededShuffle(slots, seed: cycle)
        // Swapping the first two never changes the last element (count >= 3), so the check stays local.
        if order.count >= 3, order.first == seededShuffle(slots, seed: cycle - 1).last {
            order.swapAt(0, 1)
        }
        return order
    }

    /// Fisher–Yates with a fixed generator, so the same seed gives the same order on every run and OS version.
    private static func seededShuffle(_ slots: [Int], seed: Int) -> [Int] {
        var generator = SplitMix64(seed: UInt64(bitPattern: Int64(seed)))
        var result = slots
        var i = result.count - 1
        while i > 0 {
            let j = Int(generator.next() % UInt64(i + 1))
            result.swapAt(i, j)
            i -= 1
        }
        return result
    }

    // MARK: Plan

    /// What `settings` wants at `date`, ignoring `paused`. Nil when the mode is off or there is nothing to apply.
    /// `filledSlots` limits rotation to slots that have an image (nil = no limit).
    static func plan(for settings: ScheduleSettings, filledSlots: Set<Int>?, at date: Date, calendar: Calendar) -> SchedulePlan? {
        switch settings.mode {
        case .off:
            return nil
        case .timeRules:
            guard let active = activeRule(settings.rules, at: date, calendar: calendar),
                  let next = nextRuleBoundary(settings.rules, after: date, calendar: calendar) else { return nil }
            return SchedulePlan(slot: active.rule.slot, periodStart: active.start, nextBoundary: next.date, nextSlot: next.rule.slot)
        case .rotation:
            let rotation = settings.rotation
            let slots = rotation.slots.filter { filledSlots?.contains($0) ?? true }
            let period = rotationPeriod(intervalMinutes: rotation.intervalMinutes, at: date, calendar: calendar)
            guard let slot = rotationSlot(slots, shuffle: rotation.shuffle, index: period.index),
                  let nextSlot = rotationSlot(slots, shuffle: rotation.shuffle, index: period.index + 1) else { return nil }
            return SchedulePlan(slot: slot, periodStart: period.start, nextBoundary: period.end, nextSlot: nextSlot)
        }
    }

    // MARK: Decisions

    /// The slot to apply now, or nil to leave the wallpaper alone.
    /// - Never while locked or paused.
    /// - On unlock (SPEC "Unlock order"): only if Lock did not apply anything for this unlock
    ///   and a boundary passed while locked.
    /// - A manual change (or a lock / unlock change) after the latest boundary holds until the next boundary.
    /// - Skipped when the slot is already current or empty.
    static func slotToApply(trigger: ScheduleTrigger, plan: SchedulePlan?, paused: Bool, context: ScheduleContext) -> Int? {
        guard let plan, !paused, !context.isLocked, trigger != .lock else { return nil }
        if trigger == .unlock {
            guard let lockedAt = context.lockedAt else { return nil }
            if let last = context.lastApply, last.reason == .unlock, last.date >= lockedAt { return nil }
            guard plan.periodStart > lockedAt else { return nil }
        }
        if let manual = context.lastManualChange, manual >= plan.periodStart { return nil }
        if let last = context.lastApply, last.reason != .schedule, last.date >= plan.periodStart { return nil }
        guard context.currentSlot != plan.slot, context.filledSlots.contains(plan.slot) else { return nil }
        return plan.slot
    }

    // MARK: Status text

    /// The panel's schedule line, e.g. "Time rules · today 18:00 → 3".
    static func statusText(
        settings: ScheduleSettings, plan: SchedulePlan?, now: Date, calendar: Calendar, locale: Locale = AppLanguage.shared.locale
    ) -> String {
        let mode = settings.mode.title
        switch settings.mode {
        case .off:
            return mode
        case .timeRules where settings.rules.isEmpty:
            return L("%@ · no rules yet", mode)
        case .rotation where plan == nil:
            return L("%@ · no slots chosen", mode)
        default:
            break
        }
        if settings.paused { return L("%@ · paused", mode) }
        guard let plan else { return mode }
        return L("%@ · %@ → %d", mode, boundaryText(plan.nextBoundary, now: now, calendar: calendar, locale: locale), plan.nextSlot)
    }

    /// "today 18:00", "tomorrow 08:00", or "Mon 08:00" further out.
    static func boundaryText(_ date: Date, now: Date, calendar: Calendar, locale: Locale = AppLanguage.shared.locale) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = "HH:mm"
        let time = formatter.string(from: date)
        if calendar.isDate(date, inSameDayAs: now) { return L("today %@", time) }
        if let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)),
           calendar.isDate(date, inSameDayAs: tomorrow) {
            return L("tomorrow %@", time)
        }
        formatter.locale = locale
        formatter.dateFormat = "EEE"
        return "\(formatter.string(from: date)) \(time)"
    }
}

/// Small deterministic generator (SplitMix64) for repeatable shuffles.
private struct SplitMix64 {
    private var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
