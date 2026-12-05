import Foundation
import Observation

/// Where WallSlot keeps its files: `~/Library/Application Support/WallSlot`.
enum AppPaths {
    static var supportDirectory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("WallSlot", isDirectory: true)
    }
}

/// Loads and saves `settings.json`. Every change to `settings` is written to disk right away.
@MainActor @Observable
final class SettingsStore {
    var settings: AppSettings {
        didSet { if settings != oldValue { save() } }
    }

    @ObservationIgnored let fileURL: URL

    init(directory: URL = AppPaths.supportDirectory) {
        fileURL = directory.appendingPathComponent("settings.json")
        settings = Self.load(from: fileURL)
    }

    static func load(from url: URL) -> AppSettings {
        guard let data = try? Data(contentsOf: url) else { return AppSettings() }
        do {
            return try JSONDecoder().decode(AppSettings.self, from: data)
        } catch {
            NSLog("WallSlot: could not read settings (\(error)); using defaults")
            return AppSettings()
        }
    }

    func save() {
        do {
            try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            try encoder.encode(settings).write(to: fileURL, options: .atomic)
        } catch {
            NSLog("WallSlot: could not save settings: \(error)")
        }
    }
}
