import Foundation

/// Settings owned by the Slots feature (`settings.json` → `slots`). Nothing to configure yet.
/// Pattern for every settings struct: give each field a default and decode it with
/// `c.value(.key, default:)`, so a file saved before the field existed still loads.
/// Keys from older versions (such as `hotkeysEnabled`) are ignored.
struct SlotsSettings: Codable, Equatable, Sendable {
    init() {}
    init(from decoder: Decoder) throws {}
    func encode(to encoder: Encoder) throws {
        _ = encoder.container(keyedBy: NoKeys.self)
    }

    private enum NoKeys: CodingKey {}
}
