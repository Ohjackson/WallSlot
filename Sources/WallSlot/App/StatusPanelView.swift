import AppKit
import SwiftUI

/// The panel that opens from the menu bar icon: what is applied now, the slots with an "Add Wallpaper" button,
/// the lock switch, and a footer with Settings and Quit.
struct StatusPanelView: View {
    let store: SlotStore
    @Bindable var settings: SettingsStore
    let openSettings: (SettingsTab?) -> Void
    let addPicture: (SlotPictureSource) -> Void
    let quit: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            header
            PanelDivider()
            SlotsPanelSection(store: store, addPicture: addPicture)
            PanelDivider()
            LockPanelSection(store: store, settings: settings)
            PanelDivider()
            footer
        }
        .frame(width: PanelMetrics.width)
        .background(PanelBackground())
        .clipShape(RoundedRectangle(cornerRadius: PanelMetrics.cornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: PanelMetrics.cornerRadius, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.5)
        )
    }

    // MARK: Header

    private var currentSlot: Slot? {
        store.currentSlot.flatMap { store.slot($0) }
    }

    private var header: some View {
        HStack(spacing: 12) {
            headerImage
            VStack(alignment: .leading, spacing: 2) {
                Text(PanelText.headerTitle(current: currentSlot))
                    .font(.system(size: 15, weight: .semibold))
                    .lineLimit(1)
                Text(PanelText.headerSubtitle(lockEnabled: settings.settings.lock.enabled))
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, PanelMetrics.padding)
        .padding(.vertical, 14)
    }

    @ViewBuilder
    private var headerImage: some View {
        if let index = store.currentSlot, let url = store.imageURL(for: index),
           let image = ThumbnailCache.shared.thumbnail(for: url, size: ThumbnailGeometry.headerSize, cornerRadius: 6) {
            Image(nsImage: image)
                .frame(width: ThumbnailGeometry.headerSize.width, height: ThumbnailGeometry.headerSize.height)
        } else {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 36, height: 36)
                .frame(width: ThumbnailGeometry.headerSize.width)
        }
    }

    // MARK: Footer

    private var footer: some View {
        HStack {
            Text(PanelText.versionLine)
            Spacer()
            Button(L("Open Settings")) { openSettings(nil) }
                .buttonStyle(.plain)
            Text(verbatim: "·")
            Button(L("Quit WallSlot"), action: quit)
                .buttonStyle(.plain)
        }
        .font(.system(size: 12))
        .foregroundStyle(.secondary)
        .padding(.horizontal, PanelMetrics.padding)
        .padding(.vertical, 10)
    }
}

/// Text and small decisions for the panel, kept free of SwiftUI so they can be tested.
enum PanelText {
    /// "Slot 3 · Mountain", "Slot 3" for an unnamed slot, or "No slot applied".
    static func headerTitle(current: Slot?) -> String {
        guard let slot = current else { return L("No slot applied") }
        return slot.trimmedName.isEmpty ? L("Slot %d", slot.index) : L("Slot %d · %@", slot.index, slot.trimmedName)
    }

    /// "Lock switching on" or "Lock switching off".
    static func headerSubtitle(lockEnabled: Bool) -> String {
        lockEnabled ? L("Lock switching on") : L("Lock switching off")
    }

    static var versionLine: String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev"
        return "WallSlot \(version)"
    }
}
