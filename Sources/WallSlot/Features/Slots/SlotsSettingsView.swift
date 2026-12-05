import AppKit
import SwiftUI

/// Settings tab: the 3×3 slot grid.
struct SlotsSettingsView: View {
    let store: SlotStore
    @Bindable var settings: SettingsStore
    @State private var errorMessage: String?

    private let columns = Array(repeating: GridItem(.fixed(ThumbnailGeometry.tileSize.width + 10), spacing: 10), count: 3)

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Toggle("Hotkeys ⌃⌥1 … ⌃⌥9", isOn: $settings.settings.slots.hotkeysEnabled)
                Spacer()
                Text("Click a picture to apply it. Drop an image file on a slot to set it.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(store.slots) { slot in
                    SlotTile(
                        slot: slot,
                        store: store,
                        isCurrent: store.currentSlot == slot.index,
                        showsHotkey: settings.settings.slots.hotkeysEnabled,
                        onError: { errorMessage = $0 }
                    )
                }
            }
            .frame(maxWidth: .infinity)

            if let errorMessage {
                Text(errorMessage)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .lineLimit(2)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}

/// One slot: thumbnail (click to apply, or to choose when empty), name, Choose… and Clear. Accepts dropped image files.
private struct SlotTile: View {
    let slot: Slot
    let store: SlotStore
    let isCurrent: Bool
    let showsHotkey: Bool
    let onError: (String) -> Void

    @State private var isTargeted = false

    private var size: CGSize { ThumbnailGeometry.tileSize }

    var body: some View {
        VStack(spacing: 3) {
            thumbnail
                .frame(width: size.width, height: size.height)
                .overlay(alignment: .topLeading) { numberBadge }
                .overlay(alignment: .topTrailing) {
                    if isCurrent {
                        Image(systemName: "checkmark.circle.fill")
                            .symbolRenderingMode(.palette)
                            .foregroundStyle(.white, Color.accentColor)
                            .padding(4)
                            .accessibilityLabel("Current")
                    }
                }
                .contentShape(Rectangle())
                .onTapGesture { slot.isFilled ? apply() : choose() }
                .help(slot.isFilled ? "Apply \(slot.displayName)" : "Choose an image for slot \(slot.index)")

            TextField("Slot \(slot.index)", text: nameBinding)
                .textFieldStyle(.roundedBorder)
                .controlSize(.small)

            HStack(spacing: 4) {
                Button("Choose…", action: choose)
                Spacer(minLength: 0)
                if showsHotkey {
                    Text(SlotHotKeys.hint(forSlot: slot.index))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                Button("Clear") { store.clear(slot.index) }
                    .disabled(!slot.isFilled)
            }
            .controlSize(.small)
        }
        .padding(5)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(isTargeted ? Color.accentColor.opacity(0.15) : Color.secondary.opacity(0.08))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(isTargeted ? Color.accentColor : .clear, lineWidth: 2)
        )
        .dropDestination(for: URL.self) { urls, _ in
            guard let url = SlotImageFiles.firstAccepted(urls) else { return false }
            setImage(url)
            return true
        } isTargeted: { isTargeted = $0 }
    }

    @ViewBuilder
    private var thumbnail: some View {
        if let url = store.imageURL(for: slot.index),
           let image = ThumbnailCache.shared.thumbnail(for: url, size: size, cornerRadius: 5) {
            Image(nsImage: image)
                .resizable()
                .frame(width: size.width, height: size.height)
        } else {
            RoundedRectangle(cornerRadius: 5)
                .strokeBorder(style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                .foregroundStyle(.tertiary)
                .overlay {
                    VStack(spacing: 2) {
                        Image(systemName: slot.isFilled ? "exclamationmark.triangle" : "photo.badge.plus")
                        Text(slot.isFilled ? "Image missing" : "Drop or click")
                            .font(.caption2)
                    }
                    .foregroundStyle(.secondary)
                }
        }
    }

    private var numberBadge: some View {
        Text("\(slot.index)")
            .font(.caption.weight(.semibold).monospacedDigit())
            .foregroundStyle(.white)
            .frame(minWidth: 16, minHeight: 16)
            .background(Circle().fill(Color.black.opacity(0.55)))
            .padding(4)
    }

    private var nameBinding: Binding<String> {
        let index = slot.index
        return Binding(
            get: { store.slot(index)?.name ?? "" },
            set: { store.rename(index, to: $0) }
        )
    }

    private func apply() {
        if !store.apply(slot.index, reason: .manual) {
            onError("Could not apply \(slot.displayName).")
        }
    }

    private func choose() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = SlotImageFiles.allowedContentTypes
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.message = "Choose a PNG, JPEG or HEIC image for slot \(slot.index)."
        panel.prompt = "Choose"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        setImage(url)
    }

    private func setImage(_ url: URL) {
        do {
            try store.setImage(url, for: slot.index)
        } catch {
            onError("Could not use \(url.lastPathComponent): \(error.localizedDescription)")
        }
    }
}
