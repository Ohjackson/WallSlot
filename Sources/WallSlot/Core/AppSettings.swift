import Foundation

/// Root of `settings.json`. Each feature owns its own struct (in its feature folder);
/// `general` belongs to the app. Missing keys decode to defaults, so adding a field never breaks a saved file.
struct AppSettings: Codable, Equatable, Sendable {
    var slots = SlotsSettings()
    var lock = LockSettings()
    var schedule = ScheduleSettings()
    var general = GeneralSettings()

    init() {}

    private enum CodingKeys: String, CodingKey { case slots, lock, schedule, general }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        slots = c.value(.slots, default: SlotsSettings())
        lock = c.value(.lock, default: LockSettings())
        schedule = c.value(.schedule, default: ScheduleSettings())
        general = c.value(.general, default: GeneralSettings())
    }
}

/// App-wide options shown in the General tab.
struct GeneralSettings: Codable, Equatable, Sendable {
    /// Show the current slot number next to the menu bar icon.
    var showSlotNumber = false
    /// The app's language; `.system` follows macOS.
    var language: AppLanguageChoice = .system

    init() {}

    private enum CodingKeys: String, CodingKey { case showSlotNumber, language }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        showSlotNumber = c.value(.showSlotNumber, default: false)
        language = c.value(.language, default: .system)
    }
}

extension KeyedDecodingContainer {
    /// Decodes `key`, or returns `fallback` when the key is missing or holds a value of the wrong shape.
    /// Use it in every settings struct's `init(from:)` so old files keep loading.
    func value<T: Decodable>(_ key: Key, default fallback: T) -> T {
        ((try? decodeIfPresent(T.self, forKey: key)) ?? nil) ?? fallback
    }
}
