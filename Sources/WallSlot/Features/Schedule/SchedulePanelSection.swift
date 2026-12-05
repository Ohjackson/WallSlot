import SwiftUI

/// The panel's schedule rows: mode with the next change, and the pause switch.
struct SchedulePanelSection: View {
    let store: SlotStore
    @Bindable var settings: SettingsStore

    var body: some View {
        PanelSection(title: L("Schedule")) {
            TimelineView(.everyMinute) { context in
                PanelRow(title: L("Change on a schedule"), subtitle: status(at: context.date)) {
                    Picker(L("Mode"), selection: $settings.settings.schedule.mode) {
                        ForEach(ScheduleSettings.Mode.allCases, id: \.self) { mode in
                            Text(mode.title).tag(mode)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                    .fixedSize()
                }
            }
            PanelRow(
                title: L("Pause schedule"),
                subtitle: L("While on, the schedule changes nothing. A manual change also pauses it until the next step."),
                indented: true
            ) {
                PanelToggle(isOn: $settings.settings.schedule.paused)
            }
            .disabled(settings.settings.schedule.mode == .off)
        }
    }

    private func status(at date: Date) -> String {
        let schedule = settings.settings.schedule
        let calendar = Calendar.autoupdatingCurrent
        let filled = Set(store.slots.filter(\.isFilled).map(\.index))
        let plan = ScheduleLogic.plan(for: schedule, filledSlots: filled, at: date, calendar: calendar)
        if schedule.mode == .off { return L("Off · pick time rules or rotation, then set them up in Settings") }
        return ScheduleLogic.statusText(settings: schedule, plan: plan, now: date, calendar: calendar)
    }
}
