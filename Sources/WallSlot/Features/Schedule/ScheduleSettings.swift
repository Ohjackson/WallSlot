import Foundation

/// Settings owned by the Schedule feature (`settings.json` → `schedule`).
/// Add fields with defaults and decode each with `c.value(.key, default:)` (see `SlotsSettings`).
struct ScheduleSettings: Codable, Equatable, Sendable {
    init() {}
    init(from decoder: Decoder) throws {}
    func encode(to encoder: Encoder) throws {}
}
