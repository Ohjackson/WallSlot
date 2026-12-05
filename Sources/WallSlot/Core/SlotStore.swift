import Foundation
import Observation

/// The nine slots and the one that is applied now. Saved as `slots.json`; images are copied into `Slots/`.
@MainActor @Observable
final class SlotStore {
    private(set) var slots: [Slot]
    /// The slot whose image is on the displays now, or nil (nothing applied yet, or a restored non-slot wallpaper).
    private(set) var currentSlot: Int? {
        didSet { if currentSlot != oldValue { save() } }
    }
    /// The wallpaper before each slot you applied yourself, newest last, for "Back". Kept for this run only.
    private(set) var backStack: [WallpaperSnapshot] = []
    static let backLimit = 20

    var canGoBack: Bool { !backStack.isEmpty }

    @ObservationIgnored let directory: URL
    @ObservationIgnored let slotsDirectory: URL
    @ObservationIgnored private let fileURL: URL
    @ObservationIgnored private let wallpaper: WallpaperSetting
    @ObservationIgnored private let session: SessionState
    @ObservationIgnored private let now: () -> Date

    init(
        directory: URL = AppPaths.supportDirectory,
        wallpaper: WallpaperSetting,
        session: SessionState,
        now: @escaping () -> Date = Date.init
    ) {
        self.directory = directory
        self.slotsDirectory = directory.appendingPathComponent("Slots", isDirectory: true)
        self.fileURL = directory.appendingPathComponent("slots.json")
        self.wallpaper = wallpaper
        self.session = session
        self.now = now

        let saved = Self.load(from: fileURL)
        slots = Slot.range.map { index in saved?.slots.first { $0.index == index } ?? Slot(index: index) }
        currentSlot = saved?.currentSlot

        wallpaper.onScreensChanged = { [weak self] in self?.screensChanged() }
    }

    // MARK: Reading

    func slot(_ index: Int) -> Slot? {
        slots.first { $0.index == index }
    }

    /// Full path of the slot's image, or nil for an empty slot.
    func imageURL(for index: Int) -> URL? {
        guard let name = slot(index)?.imageFileName else { return nil }
        return slotsDirectory.appendingPathComponent(name)
    }

    // MARK: Applying

    /// Sets slot `index` on every display. Returns false if the slot is empty or setting failed.
    @discardableResult
    func apply(_ index: Int, reason: ApplyReason) -> Bool {
        guard let url = imageURL(for: index) else { return false }
        let before = reason == .manual ? snapshot() : nil
        do {
            try wallpaper.set(url)
        } catch {
            NSLog("WallSlot: could not apply slot \(index): \(error)")
            return false
        }
        currentSlot = index
        if let before {
            backStack.append(before)
            if backStack.count > Self.backLimit { backStack.removeFirst(backStack.count - Self.backLimit) }
        }
        record(slot: index, reason: reason)
        return true
    }

    /// Puts back the wallpaper from before the last slot you applied yourself. Counts as a manual change.
    /// Returns false if there is nothing to go back to or the old picture could not be set.
    @discardableResult
    func goBack() -> Bool {
        guard let snapshot = backStack.popLast() else { return false }
        return restore(snapshot, reason: .manual)
    }

    /// The wallpaper now, tagged with the current slot, for restoring later.
    func snapshot() -> WallpaperSnapshot {
        var snapshot = wallpaper.snapshot()
        snapshot.slot = currentSlot
        return snapshot
    }

    /// Puts back a snapshot taken earlier: on unlock (the default reason) or for "Back".
    @discardableResult
    func restore(_ snapshot: WallpaperSnapshot, reason: ApplyReason = .unlock) -> Bool {
        do {
            try wallpaper.restore(snapshot)
        } catch {
            NSLog("WallSlot: could not restore wallpaper: \(error)")
            return false
        }
        currentSlot = snapshot.slot
        record(slot: snapshot.slot, reason: reason)
        return true
    }

    private func record(slot: Int?, reason: ApplyReason) {
        let date = now()
        session.record(AppliedChange(slot: slot, reason: reason, date: date))
    }

    /// A display was connected: give it the current slot too.
    private func screensChanged() {
        guard let index = currentSlot, let url = imageURL(for: index) else { return }
        try? wallpaper.set(url)
    }

    // MARK: Editing

    /// Copies the image at `source` into the Slots folder and puts it in slot `index`.
    func setImage(_ source: URL, for index: Int) throws {
        guard Slot.range.contains(index) else { return }
        try FileManager.default.createDirectory(at: slotsDirectory, withIntermediateDirectories: true)
        let ext = source.pathExtension.isEmpty ? "png" : source.pathExtension.lowercased()
        // A new name every time: macOS caches desktop pictures by URL, so reusing a name would not refresh.
        let fileName = "\(index)-\(UUID().uuidString.prefix(8)).\(ext)"
        try FileManager.default.copyItem(at: source, to: slotsDirectory.appendingPathComponent(fileName))
        let old = imageURL(for: index)
        update(index) { $0.imageFileName = fileName }
        if let old { try? FileManager.default.removeItem(at: old) }
    }

    /// Empties slot `index` and deletes its copied image. The name is kept.
    func clear(_ index: Int) {
        if let old = imageURL(for: index) { try? FileManager.default.removeItem(at: old) }
        update(index) { $0.imageFileName = nil }
        if currentSlot == index { currentSlot = nil }
    }

    func rename(_ index: Int, to name: String) {
        update(index) { $0.name = name }
    }

    private func update(_ index: Int, _ change: (inout Slot) -> Void) {
        guard let i = slots.firstIndex(where: { $0.index == index }) else { return }
        change(&slots[i])
        save()
    }

    // MARK: Saving

    private struct Saved: Codable {
        var slots: [Slot]
        var currentSlot: Int?
    }

    private static func load(from url: URL) -> Saved? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(Saved.self, from: data)
    }

    private func save() {
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            try encoder.encode(Saved(slots: slots, currentSlot: currentSlot)).write(to: fileURL, options: .atomic)
        } catch {
            NSLog("WallSlot: could not save slots: \(error)")
        }
    }
}
