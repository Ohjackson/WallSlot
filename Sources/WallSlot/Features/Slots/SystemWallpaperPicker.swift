import SwiftUI

/// Sheet listing the wallpapers that come with macOS. Picking one copies it into the slot.
struct SystemWallpaperPicker: View {
    let slotIndex: Int
    let onPick: (SystemWallpaper) -> Void
    let onCancel: () -> Void

    @State private var wallpapers: [SystemWallpaper] = []

    private static let thumbSize = CGSize(width: 120, height: 68)
    private let columns = [GridItem(.adaptive(minimum: thumbSize.width, maximum: thumbSize.width), spacing: 12)]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L("macOS wallpapers for slot %d", slotIndex))
                .font(.headline)

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    section(L("Pictures"), kind: .picture)
                    section(L("Colors"), kind: .color)
                    if wallpapers.isEmpty {
                        Text(L("No macOS wallpapers were found on this Mac."))
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            Text(L("Wallpapers that macOS downloads when you pick them in System Settings aren't listed."))
                .font(.caption)
                .foregroundStyle(.secondary)

            HStack {
                Spacer()
                Button(L("Cancel"), action: onCancel)
                    .keyboardShortcut(.cancelAction)
            }
        }
        .padding(16)
        .frame(width: 560, height: 640)
        .onAppear { wallpapers = SystemWallpapers.list() }
    }

    @ViewBuilder
    private func section(_ title: String, kind: SystemWallpaper.Kind) -> some View {
        let items = wallpapers.filter { $0.kind == kind }
        if !items.isEmpty {
            Text(title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)
            LazyVGrid(columns: columns, alignment: .leading, spacing: 12) {
                ForEach(items) { wallpaper in
                    Button { onPick(wallpaper) } label: { tile(wallpaper) }
                        .buttonStyle(.plain)
                        .help(L("Put %@ in slot %d", wallpaper.name, slotIndex))
                }
            }
        }
    }

    private func tile(_ wallpaper: SystemWallpaper) -> some View {
        VStack(spacing: 4) {
            Group {
                if let image = ThumbnailCache.shared.thumbnail(for: wallpaper.thumbnailURL ?? wallpaper.url, size: Self.thumbSize, cornerRadius: 6) {
                    Image(nsImage: image)
                } else {
                    RoundedRectangle(cornerRadius: 6).fill(.quaternary)
                }
            }
            .frame(width: Self.thumbSize.width, height: Self.thumbSize.height)
            Text(verbatim: wallpaper.name)
                .font(.caption)
                .lineLimit(1)
        }
        .contentShape(Rectangle())
    }
}
