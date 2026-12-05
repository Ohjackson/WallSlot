import Foundation

/// Settings owned by the Slots feature (`settings.json` → `slots`).
/// Pattern for every feature settings struct: give each field a default and decode it with
/// `c.value(.key, default:)`, so a file saved before the field existed still loads.
struct SlotsSettings: Codable, Equatable, Sendable {
    /// ⌃⌥1…9 apply slots 1…9.
    var hotkeysEnabled = true

    init() {}

    private enum CodingKeys: String, CodingKey { case hotkeysEnabled }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        hotkeysEnabled = c.value(.hotkeysEnabled, default: true)
    }
}
