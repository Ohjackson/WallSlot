import AppKit
import SwiftUI

/// Building blocks of the menu bar panel: sections with a small gray title, and rows with a title,
/// a gray description and a control on the right.
enum PanelMetrics {
    static let width: CGFloat = 360
    static let padding: CGFloat = 16
    static let cornerRadius: CGFloat = 14
}

struct PanelSection<Content: View>: View {
    var title: String?
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let title {
                Text(title)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
            }
            content
        }
        .padding(.horizontal, PanelMetrics.padding)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct PanelRow<Trailing: View>: View {
    let title: String
    var subtitle: String?
    /// Sub-options sit a little to the right of the row they belong to.
    var indented = false
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 14))
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 8)
            trailing
        }
        .padding(.leading, indented ? 20 : 0)
    }
}

struct PanelDivider: View {
    var body: some View {
        Divider()
            .padding(.horizontal, PanelMetrics.padding)
    }
}

/// Rounded gray button for a section's main action.
struct PanelButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .medium))
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color.primary.opacity(configuration.isPressed ? 0.2 : 0.1))
            )
            .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}

/// Switch on the right of a row.
struct PanelToggle: View {
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn) { EmptyView() }
            .toggleStyle(.switch)
            .labelsHidden()
    }
}

/// ⓘ next to a switch: the longer explanation shows on hover, so the row itself stays short.
struct PanelInfoIcon: View {
    let text: String

    var body: some View {
        Image(systemName: "info.circle")
            .font(.system(size: 13))
            .foregroundStyle(.secondary)
            .help(text)
            .accessibilityLabel(text)
    }
}

/// A small gray line under a section's rows, lined up with its indented sub-options.
struct PanelNote: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 12))
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.leading, 20)
    }
}

/// A text-only button in the accent color, for "go somewhere else" actions inside a section.
struct PanelLinkButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(Color.accentColor.opacity(configuration.isPressed ? 0.6 : 1))
            .contentShape(Rectangle())
    }
}

/// The blurred menu background behind the panel.
struct PanelBackground: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .menu
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}
