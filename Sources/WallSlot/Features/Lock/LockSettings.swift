import Foundation

/// Settings owned by the Lock feature (`settings.json` → `lock`).
/// Every field decodes with `c.value(.key, default:)`, so missing or unknown values fall back to defaults.
struct LockSettings: Codable, Equatable, Sendable {
    /// The menu's "Change on lock / unlock" switch. When off, lock and unlock leave the wallpaper alone.
    var enabled = true
    var onLock: LockAction = .none
    var onUnlock: UnlockAction = .none

    init() {}

    init(enabled: Bool = true, onLock: LockAction = .none, onUnlock: UnlockAction = .none) {
        self.enabled = enabled
        self.onLock = onLock
        self.onUnlock = onUnlock
    }

    private enum CodingKeys: String, CodingKey { case enabled, onLock, onUnlock }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        enabled = c.value(.enabled, default: true)
        onLock = c.value(.onLock, default: LockAction.none)
        onUnlock = c.value(.onUnlock, default: UnlockAction.none)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(enabled, forKey: .enabled)
        try c.encode(onLock, forKey: .onLock)
        try c.encode(onUnlock, forKey: .onUnlock)
    }
}

/// What to do when the screen locks. Saved as `"none"` or `"slot:N"`.
enum LockAction: Hashable, Sendable {
    case none
    case slot(Int)
}

/// What to do when the screen unlocks. Saved as `"none"`, `"restore"`, `"slot:N"` or `"schedule"`.
enum UnlockAction: Hashable, Sendable {
    case none
    /// Put back the wallpaper from before the lock.
    case restore
    case slot(Int)
    /// Apply what the schedule wants for now.
    case followSchedule
}

extension LockAction: Codable {
    var token: String {
        switch self {
        case .none: "none"
        case .slot(let index): "slot:\(index)"
        }
    }

    init?(token: String) {
        if token == "none" {
            self = .none
        } else if let index = slotIndex(from: token) {
            self = .slot(index)
        } else {
            return nil
        }
    }

    init(from decoder: Decoder) throws {
        let token = try decoder.singleValueContainer().decode(String.self)
        guard let value = Self(token: token) else {
            throw DecodingError.dataCorrupted(
                .init(codingPath: decoder.codingPath, debugDescription: "Unknown lock action \(token)")
            )
        }
        self = value
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode(token)
    }
}

extension UnlockAction: Codable {
    var token: String {
        switch self {
        case .none: "none"
        case .restore: "restore"
        case .slot(let index): "slot:\(index)"
        case .followSchedule: "schedule"
        }
    }

    init?(token: String) {
        switch token {
        case "none": self = .none
        case "restore": self = .restore
        case "schedule": self = .followSchedule
        default:
            guard let index = slotIndex(from: token) else { return nil }
            self = .slot(index)
        }
    }

    init(from decoder: Decoder) throws {
        let token = try decoder.singleValueContainer().decode(String.self)
        guard let value = Self(token: token) else {
            throw DecodingError.dataCorrupted(
                .init(codingPath: decoder.codingPath, debugDescription: "Unknown unlock action \(token)")
            )
        }
        self = value
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode(token)
    }
}

/// `"slot:N"` → N when N is a valid slot index.
private func slotIndex(from token: String) -> Int? {
    guard token.hasPrefix("slot:"), let index = Int(token.dropFirst(5)), Slot.range.contains(index) else { return nil }
    return index
}
