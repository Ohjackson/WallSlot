import Foundation

/// Settings owned by the Schedule feature (`settings.json` → `schedule`).
/// Every field has a default and is decoded with `c.value(.key, default:)`, so old or partial files keep loading.
struct ScheduleSettings: Codable, Equatable, Sendable {
    enum Mode: String, Codable, CaseIterable, Sendable {
        case off, timeRules, rotation

        var title: String {
            switch self {
            case .off: L("Off")
            case .timeRules: L("Time rules")
            case .rotation: L("Rotation")
            }
        }
    }

    var mode: Mode = .off
    /// The mode the panel's switch turns back on: the last one picked other than `.off`.
    var lastMode: Mode = .timeRules
    /// Used when `mode == .timeRules`. Kept in the user's order; the active rule is found by time.
    var rules: [TimeRule] = []
    /// Used when `mode == .rotation`.
    var rotation = RotationSettings()
    /// The menu's "Pause schedule" toggle: while true nothing is applied and no timer is armed.
    var paused = false

    init() {}

    /// The panel's on/off switch. Turning it off remembers the mode, so turning it on again picks it back up.
    var isOn: Bool {
        get { mode != .off }
        set {
            guard newValue != isOn else { return }
            if newValue {
                mode = lastMode == .off ? .timeRules : lastMode
            } else {
                lastMode = mode
                mode = .off
            }
        }
    }

    /// Time rules or rotation: the running mode, or the one the switch would turn on.
    var chosenMode: Mode {
        get { mode == .off ? (lastMode == .off ? .timeRules : lastMode) : mode }
        set {
            guard newValue != .off else { return }
            lastMode = newValue
            if mode != .off { mode = newValue }
        }
    }

    private enum CodingKeys: String, CodingKey { case mode, lastMode, rules, rotation, paused }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        mode = c.value(.mode, default: .off)
        lastMode = c.value(.lastMode, default: mode == .off ? .timeRules : mode)
        // A broken rule is dropped instead of throwing away the whole list.
        rules = c.value(.rules, default: [Lossy<TimeRule>]()).compactMap(\.value)
        rotation = c.value(.rotation, default: RotationSettings())
        paused = c.value(.paused, default: false)
    }
}

/// `HH:mm → slot N`, optionally limited to some weekdays. Saved as `{ "time": "18:00", "slot": 3, "weekdays": [] }`.
struct TimeRule: Codable, Equatable, Identifiable, Sendable {
    var id: UUID
    /// 0…23
    var hour: Int
    /// 0…59
    var minute: Int
    /// 1…9
    var slot: Int
    /// `Calendar` weekday numbers (1 = Sunday … 7 = Saturday), sorted. Empty means every day.
    var weekdays: [Int]

    init(id: UUID = UUID(), hour: Int, minute: Int, slot: Int, weekdays: [Int] = []) {
        self.id = id
        self.hour = min(max(hour, 0), 23)
        self.minute = min(max(minute, 0), 59)
        self.slot = slot
        self.weekdays = Self.normalized(weekdays)
    }

    /// "HH:mm", 24-hour.
    var timeText: String { String(format: "%02d:%02d", hour, minute) }

    func applies(onWeekday weekday: Int) -> Bool {
        weekdays.isEmpty || weekdays.contains(weekday)
    }

    static func normalized(_ weekdays: [Int]) -> [Int] {
        Array(Set(weekdays.filter { (1...7).contains($0) })).sorted()
    }

    /// Parses "HH:mm" (24-hour).
    static func parseTime(_ text: String) -> (hour: Int, minute: Int)? {
        let parts = text.split(separator: ":")
        guard parts.count == 2, let h = Int(parts[0]), let m = Int(parts[1]),
              (0...23).contains(h), (0...59).contains(m) else { return nil }
        return (h, m)
    }

    private enum CodingKeys: String, CodingKey { case id, time, slot, weekdays }

    /// Throws (so the rule is dropped) when the time or slot is missing or out of range.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        guard let time = Self.parseTime(c.value(.time, default: "")) else {
            throw DecodingError.dataCorruptedError(forKey: .time, in: c, debugDescription: "Expected HH:mm")
        }
        let slot = c.value(.slot, default: 0)
        guard Slot.range.contains(slot) else {
            throw DecodingError.dataCorruptedError(forKey: .slot, in: c, debugDescription: "Expected 1…9")
        }
        id = c.value(.id, default: UUID())
        hour = time.hour
        minute = time.minute
        self.slot = slot
        weekdays = Self.normalized(c.value(.weekdays, default: []))
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(timeText, forKey: .time)
        try c.encode(slot, forKey: .slot)
        try c.encode(weekdays, forKey: .weekdays)
    }
}

/// Every N minutes, go through the chosen slots in order or shuffled.
struct RotationSettings: Codable, Equatable, Sendable {
    static let intervalRange = 5...720

    /// 5…720
    var intervalMinutes: Int {
        didSet { intervalMinutes = Self.clampedInterval(intervalMinutes) }
    }
    /// Chosen slot numbers (1…9), ascending, no duplicates.
    var slots: [Int] {
        didSet { if slots != Self.normalized(slots) { slots = Self.normalized(slots) } }
    }
    var shuffle: Bool

    init(intervalMinutes: Int = 30, slots: [Int] = [], shuffle: Bool = false) {
        self.intervalMinutes = Self.clampedInterval(intervalMinutes)
        self.slots = Self.normalized(slots)
        self.shuffle = shuffle
    }

    static func clampedInterval(_ minutes: Int) -> Int {
        min(max(minutes, intervalRange.lowerBound), intervalRange.upperBound)
    }

    static func normalized(_ slots: [Int]) -> [Int] {
        Array(Set(slots.filter { Slot.range.contains($0) })).sorted()
    }

    private enum CodingKeys: String, CodingKey { case intervalMinutes, slots, shuffle }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        intervalMinutes = Self.clampedInterval(c.value(.intervalMinutes, default: 30))
        slots = Self.normalized(c.value(.slots, default: []))
        shuffle = c.value(.shuffle, default: false)
    }
}

/// Decodes one array element, or nil when it is malformed.
private struct Lossy<T: Decodable>: Decodable {
    let value: T?
    init(from decoder: Decoder) throws {
        value = try? T(from: decoder)
    }
}
