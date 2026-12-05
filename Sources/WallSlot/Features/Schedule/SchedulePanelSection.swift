import SwiftUI

/// The panel's schedule switch. When on, it opens up to show time rules or rotation, when the next change
/// comes, the pause switch, and a link to edit the rules or the rotation list in Settings.
struct SchedulePanelSection: View {
    let store: SlotStore
    @Bindable var settings: SettingsStore
    let editInSettings: () -> Void

    private var schedule: ScheduleSettings { settings.settings.schedule }

    var body: some View {
        PanelSection(title: L("Schedule")) {
            TimelineView(.everyMinute) { context in
                PanelRow(title: L("Change on a schedule"), subtitle: status(at: context.date)) {
                    PanelToggle(isOn: $settings.settings.schedule.isOn.animation(.snappy(duration: 0.2)))
                }
            }
            if schedule.isOn {
                Picker(L("Mode"), selection: $settings.settings.schedule.chosenMode) {
                    Text(ScheduleSettings.Mode.timeRules.title).tag(ScheduleSettings.Mode.timeRules)
                    Text(ScheduleSettings.Mode.rotation.title).tag(ScheduleSettings.Mode.rotation)
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .padding(.leading, 20)
                PanelRow(
                    title: L("Pause schedule"),
                    subtitle: L("While on, the schedule changes nothing. A manual change also pauses it until the next step."),
                    indented: true
                ) {
                    PanelToggle(isOn: $settings.settings.schedule.paused)
                }
                Button(schedule.mode == .rotation ? L("Edit Rotation…") : L("Edit Time Rules…"), action: editInSettings)
                    .buttonStyle(PanelLinkButtonStyle())
                    .padding(.leading, 20)
            }
        }
    }

    private func status(at date: Date) -> String {
        if !schedule.isOn { return L("Off · slots change only when you pick one") }
        let calendar = Calendar.autoupdatingCurrent
        let filled = Set(store.slots.filter(\.isFilled).map(\.index))
        let plan = ScheduleLogic.plan(for: schedule, filledSlots: filled, at: date, calendar: calendar)
        return ScheduleLogic.statusText(settings: schedule, plan: plan, now: date, calendar: calendar)
    }
}
