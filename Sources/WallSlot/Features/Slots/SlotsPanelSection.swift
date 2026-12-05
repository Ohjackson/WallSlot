import SwiftUI

/// The panel's slot grid: all nine slots, click a filled one to apply it, an empty one to open Settings.
struct SlotsPanelSection: View {
    let store: SlotStore
    let openSettings: () -> Void

    private let columns = Array(repeating: GridItem(.fixed(ThumbnailGeometry.panelSize.width), spacing: 8), count: 3)

    var body: some View {
        PanelSection(title: L("Slots")) {
            LazyVGrid(columns: columns, alignment: .leading, spacing: 10) {
                ForEach(SlotsPanelLogic.tiles(slots: store.slots, current: store.currentSlot)) { tile in
                    PanelSlotTile(tile: tile, imageURL: store.imageURL(for: tile.index)) {
                        if tile.isFilled {
                            store.apply(tile.index, reason: .manual)
                        } else {
                            openSettings()
                        }
                    }
                }
            }
            if !store.slots.contains(where: \.isFilled) {
                Text(L("Click an empty slot to add a picture in Settings."))
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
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
                Text(tile.isFilled ? tile.title : L("Empty"))
                    .font(.system(size: 11))
                    .foregroundStyle(tile.isFilled ? .primary : .secondary)
                    .lineLimit(1)
                    .frame(width: size.width, alignment: .leading)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(tile.isFilled ? L("Apply %@", tile.title) : L("Add a picture in Settings"))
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
                    Image(systemName: tile.isFilled ? "exclamationmark.triangle" : "plus")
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
