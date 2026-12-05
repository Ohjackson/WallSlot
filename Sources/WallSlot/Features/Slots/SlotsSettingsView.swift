import AppKit
import PhotosUI
import SwiftUI

/// Settings tab: the 3×3 slot grid.
struct SlotsSettingsView: View {
    let store: SlotStore
    @Bindable var settings: SettingsStore
    /// Set when the panel's "Add Wallpaper" opened Settings; the matching slot opens its chooser and clears it.
    @Binding var pendingPicture: SlotPictureRequest?
    @State private var errorMessage: String?

    private let columns = Array(repeating: GridItem(.fixed(ThumbnailGeometry.tileSize.width + 10), spacing: 10), count: 3)

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L("Click a picture to apply it. Drop an image file on a slot to set it."))
                .font(.caption)
                .foregroundStyle(.secondary)

            if !store.slots.contains(where: \.isFilled) {
                HStack {
                    Text(L("No slots saved yet. Start with the wallpaper that's on now?"))
                        .font(.callout)
                    Spacer()
                    Button(L("Save Current Wallpaper")) {
                        errorMessage = SaveCurrentWallpaper.run(store)
                    }
                }
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 8).fill(Color.accentColor.opacity(0.12)))
            }

            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(store.slots) { slot in
                    SlotTile(
                        slot: slot,
                        store: store,
                        isCurrent: store.currentSlot == slot.index,
                        pendingPicture: $pendingPicture,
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
    @Binding var pendingPicture: SlotPictureRequest?
    let onError: (String) -> Void

    @State private var isTargeted = false
    @State private var showsSystemWallpapers = false
    @State private var showsPhotos = false
    @State private var photo: PhotosPickerItem?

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
                            .accessibilityLabel(L("Current"))
                    }
                }
                .contentShape(Rectangle())
                .onTapGesture { slot.isFilled ? apply() : choose() }
                .help(slot.isFilled ? L("Apply %@", slot.displayName) : L("Choose a picture for slot %d", slot.index))

            TextField(L("Slot %d", slot.index), text: nameBinding)
                .textFieldStyle(.roundedBorder)
                .controlSize(.small)

            HStack(spacing: 4) {
                Menu {
                    Button(L("From a File…"), action: choose)
                    Button(L("From Photos…")) { showsPhotos = true }
                    Button(L("macOS Wallpapers…")) { showsSystemWallpapers = true }
                } label: {
                    Text(L("Choose…"))
                }
                .fixedSize()
                Spacer(minLength: 0)
                Button(L("Clear")) { store.clear(slot.index) }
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
        .onChange(of: pendingPicture, initial: true) { _, request in
            guard let request, request.slot == slot.index else { return }
            pendingPicture = nil
            // After the window is up, so the open panel, sheet or Photos picker has somewhere to attach.
            DispatchQueue.main.async {
                switch request.source {
                case .file: choose()
                case .photos: showsPhotos = true
                case .macOS: showsSystemWallpapers = true
                }
            }
        }
        .photosPicker(isPresented: $showsPhotos, selection: $photo, matching: .images, photoLibrary: .shared())
        .onChange(of: photo) { _, item in
            guard let item else { return }
            photo = nil
            Task { await importPhoto(item) }
        }
        .sheet(isPresented: $showsSystemWallpapers) {
            SystemWallpaperPicker(
                slotIndex: slot.index,
                onPick: { wallpaper in
                    showsSystemWallpapers = false
                    if setImage(wallpaper.url), slot.trimmedName.isEmpty { store.rename(slot.index, to: wallpaper.name) }
                },
                onCancel: { showsSystemWallpapers = false }
            )
        }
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
                        Text(slot.isFilled ? L("Picture missing") : L("Drop or click"))
                            .font(.caption2)
                    }
                    .foregroundStyle(.secondary)
                }
        }
    }

    private var numberBadge: some View {
        Text(verbatim: "\(slot.index)")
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
            onError(L("Could not apply %@.", slot.displayName))
        }
    }

    private func choose() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = SlotImageFiles.allowedContentTypes
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.message = L("Choose a PNG, JPEG or HEIC picture for slot %d.", slot.index)
        panel.prompt = L("Choose")
        guard panel.runModal() == .OK, let url = panel.url else { return }
        setImage(url)
    }

    /// Copies a picture chosen in the Photos picker into the slot.
    private func importPhoto(_ item: PhotosPickerItem) async {
        do {
            guard let data = try await item.loadTransferable(type: Data.self) else { throw PhotoImport.Failure() }
            let file = try PhotoImport.write(data, contentType: item.supportedContentTypes.first)
            defer { try? FileManager.default.removeItem(at: file) } // our own temporary copy; the slot keeps its own
            setImage(file)
        } catch {
            onError(L("Could not use the photo: %@", error.localizedDescription))
        }
    }

    @discardableResult
    private func setImage(_ url: URL) -> Bool {
        do {
            try store.setImage(url, for: slot.index)
            return true
        } catch {
            onError(L("Could not use %@: %@", url.lastPathComponent, error.localizedDescription))
            return false
        }
    }
}
