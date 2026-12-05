import AppKit
import Carbon.HIToolbox
import UniformTypeIdentifiers

/// ⌃⌥1…9: which key belongs to which slot. Pure, so it can be tested without registering anything.
enum SlotHotKeys {
    /// Four-char signature for WallSlot's Carbon hotkey ids ("WSlt").
    static let signature: OSType = 0x5753_6C74

    /// Carbon modifier flags for ⌃⌥.
    static let carbonModifiers = UInt32(controlKey | optionKey)

    /// The same modifiers as a menu key-equivalent mask.
    static let menuModifiers: NSEvent.ModifierFlags = [.control, .option]

    /// Virtual key codes of the number row keys 1…9 (US layout positions).
    private static let keyCodes: [Int: UInt32] = [
        1: UInt32(kVK_ANSI_1), 2: UInt32(kVK_ANSI_2), 3: UInt32(kVK_ANSI_3),
        4: UInt32(kVK_ANSI_4), 5: UInt32(kVK_ANSI_5), 6: UInt32(kVK_ANSI_6),
        7: UInt32(kVK_ANSI_7), 8: UInt32(kVK_ANSI_8), 9: UInt32(kVK_ANSI_9),
    ]

    static func keyCode(forSlot slot: Int) -> UInt32? {
        keyCodes[slot]
    }

    static func slot(forKeyCode keyCode: UInt32) -> Int? {
        keyCodes.first { $0.value == keyCode }?.key
    }

    /// The hotkey id registered for a slot: the slot number itself.
    static func hotKeyID(forSlot slot: Int) -> UInt32? {
        Slot.range.contains(slot) ? UInt32(slot) : nil
    }

    /// The slot a fired hotkey stands for, or nil if the id is not one of ours.
    static func slot(forHotKeyID id: UInt32, signature: OSType) -> Int? {
        guard signature == Self.signature, Slot.range.contains(Int(id)) else { return nil }
        return Int(id)
    }

    /// Hint shown in Settings, e.g. "⌃⌥3".
    static func hint(forSlot slot: Int) -> String {
        "⌃⌥\(slot)"
    }
}

/// What the Slots menu section shows, decided without AppKit.
struct SlotMenuEntry: Equatable {
    var index: Int
    var title: String
    var isCurrent: Bool
    /// "1"…"9" when hotkeys are on (shown with ⌃⌥), otherwise empty.
    var keyEquivalent: String
    var imageFileName: String
}

enum SlotsMenuLogic {
    static let emptyHint = "No slots yet — choose images in Settings"

    /// "1  Mountain" (two spaces), or "1  Slot 1" for a blank name.
    static func title(for slot: Slot) -> String {
        "\(slot.index)  \(slot.displayName)"
    }

    /// Filled slots in order. An empty result means the menu shows `emptyHint`.
    static func entries(slots: [Slot], current: Int?, hotkeysEnabled: Bool) -> [SlotMenuEntry] {
        slots
            .filter(\.isFilled)
            .sorted { $0.index < $1.index }
            .map { slot in
                SlotMenuEntry(
                    index: slot.index,
                    title: title(for: slot),
                    isCurrent: slot.index == current,
                    keyEquivalent: hotkeysEnabled ? String(slot.index) : "",
                    imageFileName: slot.imageFileName ?? ""
                )
            }
    }
}

/// Which files a slot accepts: PNG, JPEG and HEIC.
enum SlotImageFiles {
    static let allowedContentTypes: [UTType] = [.png, .jpeg, .heic]

    static func isAccepted(_ url: URL) -> Bool {
        guard url.isFileURL, !url.hasDirectoryPath else { return false }
        guard let type = UTType(filenameExtension: url.pathExtension.lowercased()) else { return false }
        return allowedContentTypes.contains { type.conforms(to: $0) }
    }

    /// The first acceptable file among dropped URLs.
    static func firstAccepted(_ urls: [URL]) -> URL? {
        urls.first(where: isAccepted)
    }
}

/// Geometry for thumbnails: fill a box, crop the overflow, and decode no more pixels than needed.
enum ThumbnailGeometry {
    /// Menu thumbnail: 24×16 pt (wallpapers are wide, so a wide box crops less).
    static let menuSize = CGSize(width: 24, height: 16)
    /// Settings tile thumbnail.
    static let tileSize = CGSize(width: 168, height: 66)

    /// Scale that makes `image` cover `box` (aspect fill).
    static func fillScale(image: CGSize, box: CGSize) -> CGFloat {
        guard image.width > 0, image.height > 0 else { return 1 }
        return max(box.width / image.width, box.height / image.height)
    }

    /// Longest side, in pixels, to decode so the thumbnail still covers `box` at `scale`.
    /// Never more than the image itself; at least 1.
    static func maxPixelSize(image: CGSize, box: CGSize, scale: CGFloat) -> Int {
        let longest = max(image.width, image.height)
        guard longest > 0 else { return Int((max(box.width, box.height) * scale * 2).rounded(.up)) }
        let needed = (longest * fillScale(image: image, box: box) * scale).rounded(.up)
        return max(1, Int(min(needed, longest)))
    }

    /// The centered part of an image of size `image` that has the aspect ratio of `box`.
    static func cropRect(image: CGSize, box: CGSize) -> CGRect {
        guard image.width > 0, image.height > 0, box.width > 0, box.height > 0 else {
            return CGRect(origin: .zero, size: image)
        }
        let boxAspect = box.width / box.height
        let imageAspect = image.width / image.height
        if imageAspect > boxAspect {
            let width = image.height * boxAspect
            return CGRect(x: (image.width - width) / 2, y: 0, width: width, height: image.height)
        } else {
            let height = image.width / boxAspect
            return CGRect(x: 0, y: (image.height - height) / 2, width: image.width, height: height)
        }
    }

    /// Cache key: slot image file names are unique per image, so name + size is enough.
    static func cacheKey(fileName: String, size: CGSize, scale: CGFloat) -> String {
        "\(fileName)@\(Int(size.width))x\(Int(size.height))@\(Int(scale))x"
    }
}
