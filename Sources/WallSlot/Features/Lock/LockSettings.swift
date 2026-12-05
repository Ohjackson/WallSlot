import Foundation

/// Settings owned by the Lock feature (`settings.json` → `lock`).
/// Add fields with defaults and decode each with `c.value(.key, default:)` (see `SlotsSettings`).
struct LockSettings: Codable, Equatable, Sendable {
    init() {}
    init(from decoder: Decoder) throws {}
    func encode(to encoder: Encoder) throws {}
}
