import Foundation

/// One of the nine wallpaper slots. The image lives in `SlotStore.slotsDirectory` under `imageFileName`.
struct Slot: Codable, Equatable, Identifiable, Sendable {
    static let range = 1...9

    /// 1…9.
    var index: Int
    var name: String
    /// File name inside the Slots folder, or nil for an empty slot.
    var imageFileName: String?

    var id: Int { index }
    var isFilled: Bool { imageFileName != nil }

    /// The user's name, trimmed; empty when there is none.
    var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// Name for menus: the user's name, or "Slot N" when it is blank.
    var displayName: String {
        trimmedName.isEmpty ? L("Slot %d", index) : trimmedName
    }

    init(index: Int, name: String = "", imageFileName: String? = nil) {
        self.index = index
        self.name = name
        self.imageFileName = imageFileName
    }

    private enum CodingKeys: String, CodingKey { case index, name, imageFileName }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        index = try c.decode(Int.self, forKey: .index)
        name = c.value(.name, default: "")
        imageFileName = c.value(.imageFileName, default: nil)
    }
}

/// Why a wallpaper change happened. Priority when they compete: manual > lock / unlock > schedule.
enum ApplyReason: String, Codable, Sendable {
    case manual, lock, unlock, schedule
}
