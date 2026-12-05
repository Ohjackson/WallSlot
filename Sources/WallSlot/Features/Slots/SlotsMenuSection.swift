import AppKit

/// Menu items for the slots (top of the menu). Rebuilt each time the menu opens.
@MainActor
enum SlotsMenuSection {
    static func items(store: SlotStore, settings: SettingsStore) -> [NSMenuItem] {
        let entries = SlotsMenuLogic.entries(
            slots: store.slots,
            current: store.currentSlot
        )
        let cache = ThumbnailCache.shared
        cache.prune(keeping: Set(store.slots.compactMap(\.imageFileName)))

        guard !entries.isEmpty else {
            let hint = NSMenuItem(title: SlotsMenuLogic.emptyHint, action: nil, keyEquivalent: "")
            hint.isEnabled = false
            return [hint]
        }

        return entries.map { entry in
            let index = entry.index
            let item = ActionMenuItem(title: entry.title) { [weak store] in
                store?.apply(index, reason: .manual)
            }
            item.state = entry.isCurrent ? .on : .off
            if let url = store.imageURL(for: index) {
                item.image = cache.thumbnail(for: url, size: ThumbnailGeometry.menuSize)
            }
            return item
        }
    }
}
