import AppKit

/// Menu items for the schedule (status line, pause). Rebuilt each time the menu opens.
@MainActor
enum ScheduleMenuSection {
    static func items(store: SlotStore, settings: SettingsStore) -> [NSMenuItem] {
        let schedule = settings.settings.schedule
        let now = Date()
        let calendar = Calendar.autoupdatingCurrent
        let filled = Set(store.slots.filter(\.isFilled).map(\.index))
        let plan = ScheduleLogic.plan(for: schedule, filledSlots: filled, at: now, calendar: calendar)

        let status = NSMenuItem(
            title: ScheduleLogic.statusText(settings: schedule, plan: plan, now: now, calendar: calendar),
            action: nil, keyEquivalent: ""
        )
        status.isEnabled = false

        let pause = ActionMenuItem(title: "Pause schedule") {
            settings.settings.schedule.paused.toggle()
        }
        pause.state = schedule.paused ? .on : .off
        pause.isEnabled = schedule.mode != .off

        return [status, pause]
    }
}
