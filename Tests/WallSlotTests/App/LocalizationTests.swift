import Foundation
import XCTest
@testable import WallSlot

/// Keeps the Korean translation in step with the source: every `L("…")` key is translated,
/// no translation is left over, format specifiers match, and no SwiftUI view takes a raw literal
/// (SwiftUI would look it up itself and skip `L`).
final class LocalizationTests: XCTestCase {
    private static let root = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent() // App
        .deletingLastPathComponent() // WallSlotTests
        .deletingLastPathComponent() // Tests
        .deletingLastPathComponent() // package root

    private static func sourceFiles() throws -> [(name: String, text: String)] {
        let sources = root.appendingPathComponent("Sources")
        let enumerator = FileManager.default.enumerator(at: sources, includingPropertiesForKeys: nil)
        var files: [(String, String)] = []
        while let url = enumerator?.nextObject() as? URL {
            guard url.pathExtension == "swift" else { continue }
            files.append((url.lastPathComponent, try String(contentsOf: url, encoding: .utf8)))
        }
        return files
    }

    /// Keys used as `L("…")`, with Swift string escapes undone.
    private static func sourceKeys() throws -> Set<String> {
        let regex = try NSRegularExpression(pattern: #"\bL\("((?:[^"\\]|\\.)*)""#)
        var keys = Set<String>()
        for file in try sourceFiles() {
            let range = NSRange(file.text.startIndex..., in: file.text)
            for match in regex.matches(in: file.text, range: range) {
                let raw = String(file.text[Range(match.range(at: 1), in: file.text)!])
                keys.insert(raw.replacingOccurrences(of: #"\""#, with: "\"").replacingOccurrences(of: #"\\"#, with: "\\"))
            }
        }
        return keys
    }

    private static func strings(_ language: String) throws -> [String: String] {
        let url = root.appendingPathComponent("Resources/\(language).lproj/Localizable.strings")
        let data = try Data(contentsOf: url)
        if String(decoding: data, as: UTF8.self).contains("=") == false { return [:] }
        return try XCTUnwrap(PropertyListSerialization.propertyList(from: data, format: nil) as? [String: String])
    }

    private static func specifiers(_ text: String) -> [String] {
        let regex = try! NSRegularExpression(pattern: #"%(?:\d+\$)?[@dlfs]"#)
        let range = NSRange(text.startIndex..., in: text)
        return regex.matches(in: text, range: range).map { String(text[Range($0.range, in: text)!]) }.sorted()
    }

    func testEveryKeyHasAKoreanTranslation() throws {
        let keys = try Self.sourceKeys()
        let korean = try Self.strings("ko")
        XCTAssertFalse(keys.isEmpty)
        XCTAssertEqual(keys.subtracting(korean.keys).sorted(), [], "Missing in ko.lproj")
    }

    func testNoUnusedKoreanTranslations() throws {
        let keys = try Self.sourceKeys()
        let korean = try Self.strings("ko")
        XCTAssertEqual(Set(korean.keys).subtracting(keys).sorted(), [], "Unused in ko.lproj")
    }

    func testFormatSpecifiersMatch() throws {
        for (key, value) in try Self.strings("ko") {
            XCTAssertEqual(Self.specifiers(key), Self.specifiers(value), "Specifiers differ for \"\(key)\"")
        }
    }

    func testEnglishFileHasNoEntries() throws {
        XCTAssertEqual(try Self.strings("en"), [:])
    }

    func testKeysAreNotInterpolated() throws {
        for key in try Self.sourceKeys() {
            XCTAssertFalse(key.contains(#"\("#), "Interpolated key \"\(key)\" cannot be translated")
        }
    }

    func testNoRawLiteralsInSwiftUIViews() throws {
        let patterns = ["Text(\"", "Toggle(\"", "Button(\"", "Picker(\"", "Label(\"", "Section(\"", "TextField(\"",
                        "LabeledContent(\"", "Stepper(\"", "DatePicker(\"", ".help(\"", ".accessibilityLabel(\""]
        for file in try Self.sourceFiles() {
            for pattern in patterns where file.text.contains(pattern) {
                XCTFail("\(file.name) uses \(pattern)…) — wrap the text in L(…) or use verbatim:")
            }
        }
    }
}

final class AppLanguageTests: XCTestCase {
    private static let resources = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Resources")

    func testPickingALanguageSwitchesTheTranslation() throws {
        let language = AppLanguage(base: try XCTUnwrap(Bundle(url: Self.resources)))
        XCTAssertEqual(language.string("Recent activity"), "Recent activity")
        language.set(.korean)
        XCTAssertEqual(language.string("Recent activity"), "최근 활동")
        XCTAssertEqual(language.locale.identifier, "ko_KR")
        XCTAssertEqual(language.calendar.shortStandaloneWeekdaySymbols.first, "일")
        language.set(.english)
        XCTAssertEqual(language.string("Recent activity"), "Recent activity")
        language.set(.system)
        XCTAssertEqual(language.string("Recent activity"), "Recent activity")
    }

    func testOldSettingsFileDefaultsToSystemLanguage() throws {
        let decoded = try JSONDecoder().decode(GeneralSettings.self, from: Data(#"{"showSlotNumber":true}"#.utf8))
        XCTAssertEqual(decoded.language, .system)
        var general = GeneralSettings()
        general.language = .korean
        let round = try JSONDecoder().decode(GeneralSettings.self, from: JSONEncoder().encode(general))
        XCTAssertEqual(round.language, .korean)
    }
}
