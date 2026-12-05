import SwiftUI

/// The panel's slot grid: the saved slots only; click one to apply it.
/// With nothing saved yet, it points to Settings.
struct SlotsPanelSection: View {
    let store: SlotStore
    let openSettings: () -> Void

    private let columns = Array(repeating: GridItem(.fixed(ThumbnailGeometry.panelSize.width), spacing: 8), count: 3)

    var body: some View {
        let tiles = SlotsPanelLogic.tiles(slots: store.slots, current: store.currentSlot)
        PanelSection(title: L("Slots")) {
            if tiles.isEmpty {
                Text(L("No slots saved yet. Add pictures in Settings."))
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                LazyVGrid(columns: columns, alignment: .leading, spacing: 10) {
                    ForEach(tiles) { tile in
                        PanelSlotTile(tile: tile, imageURL: store.imageURL(for: tile.index)) {
                            store.apply(tile.index, reason: .manual)
                        }
                    }
                }
            }
        }
    }
}

private struct PanelSlotTile: View {
    let tile: SlotTileModel
    let imageURL: URL?
    let action: () -> Void

    private var size: CGSize { ThumbnailGeometry.panelSize }

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 4) {
                picture
                    .frame(width: size.width, height: size.height)
                    .overlay(alignment: .topLeading) { badge }
                    .overlay {
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .strokeBorder(tile.isCurrent ? Color.accentColor : .clear, lineWidth: 2)
                    }
                Text(verbatim: tile.title)
                    .font(.system(size: 11))
                    .lineLimit(1)
                    .frame(width: size.width, alignment: .leading)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(L("Apply %@", tile.title))
        .accessibilityLabel(tile.isCurrent ? L("%@, current", tile.title) : tile.title)
    }

    @ViewBuilder
    private var picture: some View {
        if let imageURL, let image = ThumbnailCache.shared.thumbnail(for: imageURL, size: size, cornerRadius: 7) {
            Image(nsImage: image)
        } else {
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .strokeBorder(style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                .foregroundStyle(.tertiary)
                .overlay {
                    Image(systemName: "exclamationmark.triangle")
                        .foregroundStyle(.secondary)
                }
        }
    }

    private var badge: some View {
        HStack(spacing: 3) {
            Text(verbatim: "\(tile.index)")
            if tile.isCurrent {
                Image(systemName: "checkmark")
            }
        }
        .font(.system(size: 10, weight: .semibold).monospacedDigit())
        .foregroundStyle(.white)
        .padding(.horizontal, 5)
        .frame(minWidth: 16, minHeight: 16)
        .background(Capsule().fill(tile.isCurrent ? Color.accentColor : Color.black.opacity(0.55)))
        .padding(4)
    }
}
