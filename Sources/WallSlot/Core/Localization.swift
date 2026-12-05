import Foundation

/// Looks up `key` in the app's `Localizable.strings` (`Resources/<lang>.lproj`, copied into the app by
/// `scripts/build-app.sh`). The key is the English text, so a missing translation (or a test run) shows English.
/// Every UI string goes through `L`; a test checks that each key has a Korean translation.
func L(_ key: String) -> String {
    Bundle.main.localizedString(forKey: key, value: key, table: nil)
}

/// `L` for format strings, e.g. `L("Slot %d", 3)`.
func L(_ key: String, _ arguments: any CVarArg...) -> String {
    String(format: L(key), locale: Locale.current, arguments: arguments)
}
