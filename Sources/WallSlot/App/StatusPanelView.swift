import AppKit
import SwiftUI

/// The panel that opens from the menu bar icon: what is applied now, the slots, lock and schedule switches,
/// two actions, and the recent wallpaper changes.
struct StatusPanelView: View {
    let store: SlotStore
    @Bindable var settings: SettingsStore
    let session: SessionState
    let openSettings: () -> Void
    let quit: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            header
            PanelDivider()
            SlotsPanelSection(store: store, openSettings: openSettings)
            PanelDivider()
            LockPanelSection(store: store, settings: settings)
            PanelDivider()
            SchedulePanelSection(store: store, settings: settings)
            PanelDivider()
            actions
            PanelDivider()
            activity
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
        TimelineView(.everyMinute) { context in
            HStack(spacing: 12) {
                headerImage
                VStack(alignment: .leading, spacing: 2) {
                    Text(PanelText.headerTitle(current: currentSlot))
                        .font(.system(size: 15, weight: .semibold))
                        .lineLimit(1)
                    Text(PanelText.headerSubtitle(
                        schedule: settings.settings.schedule,
                        scheduleStatus: scheduleStatus(at: context.date),
                        lockEnabled: settings.settings.lock.enabled
                    ))
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, PanelMetrics.padding)
            .padding(.vertical, 14)
        }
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

    private func scheduleStatus(at date: Date) -> String {
        let schedule = settings.settings.schedule
        let calendar = Calendar.autoupdatingCurrent
        let filled = Set(store.slots.filter(\.isFilled).map(\.index))
        let plan = ScheduleLogic.plan(for: schedule, filledSlots: filled, at: date, calendar: calendar)
        return ScheduleLogic.statusText(settings: schedule, plan: plan, now: date, calendar: calendar)
    }

    // MARK: Actions

    private var automationIsOn: Bool {
        PanelText.automationIsOn(settings.settings)
    }

    private var actions: some View {
        HStack {
            Button(L("Open Settings"), action: openSettings)
            Spacer()
            Button(automationIsOn ? L("Stop automatic changes") : L("Resume automatic changes")) {
                settings.settings = PanelText.settingAutomation(settings.settings, on: !automationIsOn)
            }
        }
        .buttonStyle(PanelButtonStyle())
        .padding(.horizontal, PanelMetrics.padding)
        .padding(.vertical, 12)
    }

    // MARK: Recent activity

    private var activity: some View {
        PanelSection(title: L("Recent activity")) {
            if session.history.isEmpty {
                Text(L("Nothing yet. Changes you make or that happen automatically show up here."))
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(Array(session.history.prefix(PanelText.activityLimit).enumerated()), id: \.offset) { _, change in
                        HStack(alignment: .firstTextBaseline, spacing: 12) {
                            Text(PanelText.time(change.date))
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                                .frame(width: 72, alignment: .leading)
                            Text(PanelText.activity(change, slot: change.slot.flatMap { store.slot($0) }))
                                .lineLimit(1)
                        }
                        .font(.system(size: 13))
                    }
                }
            }
        }
    }

    // MARK: Footer

    private var footer: some View {
        HStack {
            Text(PanelText.versionLine)
            Spacer()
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
    static let activityLimit = 6

    /// "Slot 3 · Mountain", "Slot 3" for an unnamed slot, or "No slot applied".
    static func headerTitle(current: Slot?) -> String {
        guard let slot = current else { return L("No slot applied") }
        return slot.trimmedName.isEmpty ? L("Slot %d", slot.index) : L("Slot %d · %@", slot.index, slot.trimmedName)
    }

    /// "Time rules · today 18:00 → 3 · Lock switching on".
    static func headerSubtitle(schedule: ScheduleSettings, scheduleStatus: String, lockEnabled: Bool) -> String {
        let scheduleText = schedule.mode == .off ? L("Schedule off") : scheduleStatus
        let lockText = lockEnabled ? L("Lock switching on") : L("Lock switching off")
        return "\(scheduleText) · \(lockText)"
    }

    static func reason(_ reason: ApplyReason) -> String {
        switch reason {
        case .manual: L("chosen by you")
        case .lock: L("screen locked")
        case .unlock: L("screen unlocked")
        case .schedule: L("schedule")
        }
    }

    /// "Slot 3 · Mountain · schedule", or "Previous wallpaper back · screen unlocked" for a restore.
    static func activity(_ change: AppliedChange, slot: Slot?) -> String {
        let what: String
        if let index = change.slot {
            what = slot.map(headerTitle(current:)) ?? L("Slot %d", index)
        } else {
            what = L("Previous wallpaper back")
        }
        return "\(what) · \(reason(change.reason))"
    }

    /// Short local time, e.g. "7:49 PM" or "오후 7:49".
    static func time(_ date: Date, locale: Locale = AppLanguage.shared.locale) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.dateStyle = .none
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }

    /// True when lock / unlock switching or the schedule can still change the wallpaper by itself.
    static func automationIsOn(_ settings: AppSettings) -> Bool {
        let lock = settings.lock.enabled && (settings.lock.onLock != .none || settings.lock.onUnlock != .none)
        let schedule = settings.schedule.mode != .off && !settings.schedule.paused
        return lock || schedule
    }

    /// Turns lock switching and the schedule off (pausing the schedule, so its rules stay) or back on.
    static func settingAutomation(_ settings: AppSettings, on: Bool) -> AppSettings {
        var settings = settings
        settings.lock.enabled = on
        settings.schedule.paused = !on
        return settings
    }

    static var versionLine: String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev"
        return "WallSlot \(version)"
    }
}
