import Foundation
import Observation

/// The language the app shows: the Mac's language, or one picked in Settings → General.
enum AppLanguageChoice: String, Codable, CaseIterable, Sendable {
    case system, english, korean

    /// `.lproj` folder name, or nil to follow macOS.
    var code: String? {
        switch self {
        case .system: nil
        case .english: "en"
        case .korean: "ko"
        }
    }
}

/// Which translation `L` reads from. Views that call `L` read `bundle`, so SwiftUI redraws them when it changes.
@Observable
final class AppLanguage: @unchecked Sendable {
    /// Written on the main thread only (the app delegate keeps it in step with the settings).
    static let shared = AppLanguage()

    /// Not observed: the app delegate calls `set` from inside an observation of the settings, and reading
    /// `choice` there would make every `set` trigger itself again.
    @ObservationIgnored private(set) var choice: AppLanguageChoice = .system
    private(set) var bundle: Bundle
    private(set) var locale: Locale = .autoupdatingCurrent

    @ObservationIgnored private let base: Bundle

    /// `base` holds the `.lproj` folders (the app bundle, or a test's resources).
    init(base: Bundle = .main) {
        self.base = base
        self.bundle = base
    }

    func set(_ choice: AppLanguageChoice) {
        guard choice != self.choice else { return }
        self.choice = choice
        if let code = choice.code, let path = base.path(forResource: code, ofType: "lproj"), let bundle = Bundle(path: path) {
            self.bundle = bundle
            locale = Locale(identifier: code == "ko" ? "ko_KR" : "en_US")
        } else {
            bundle = base
            locale = .autoupdatingCurrent
        }
    }

    func string(_ key: String) -> String {
        bundle.localizedString(forKey: key, value: key, table: nil)
    }

    /// A calendar for weekday names in the chosen language.
    var calendar: Calendar {
        var calendar = Calendar.autoupdatingCurrent
        calendar.locale = locale
        return calendar
    }
}

/// Looks up `key` in the app's `Localizable.strings` (`Resources/<lang>.lproj`, copied into the app by
/// `scripts/build-app.sh`), in the language from `AppLanguage`. The key is the English text, so a missing
/// translation (or a test run) shows English. Every UI string goes through `L`; a test checks that each key
/// has a Korean translation.
func L(_ key: String) -> String {
    AppLanguage.shared.string(key)
}

/// `L` for format strings, e.g. `L("Slot %d", 3)`.
func L(_ key: String, _ arguments: any CVarArg...) -> String {
    String(format: L(key), locale: AppLanguage.shared.locale, arguments: arguments)
}
