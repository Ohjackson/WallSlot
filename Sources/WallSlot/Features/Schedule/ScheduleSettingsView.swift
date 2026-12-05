import SwiftUI

/// Settings tab: schedule mode, time rules and rotation.
struct ScheduleSettingsView: View {
    let store: SlotStore
    @Bindable var settings: SettingsStore

    private var schedule: Binding<ScheduleSettings> { $settings.settings.schedule }

    var body: some View {
        Form {
            Section {
                Picker("Mode", selection: schedule.mode) {
                    ForEach(ScheduleSettings.Mode.allCases, id: \.self) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                if settings.settings.schedule.mode != .off {
                    Toggle("Pause schedule", isOn: schedule.paused)
                }
            } footer: {
                Text("A manual slot change holds until the next scheduled change.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            switch settings.settings.schedule.mode {
            case .off:
                EmptyView()
            case .timeRules:
                TimeRulesEditor(store: store, rules: schedule.rules)
            case .rotation:
                RotationEditor(store: store, rotation: schedule.rotation)
            }
        }
        .formStyle(.grouped)
    }
}

// MARK: - Time rules

private struct TimeRulesEditor: View {
    let store: SlotStore
    @Binding var rules: [TimeRule]

    var body: some View {
        Section {
            if rules.isEmpty {
                Text("No rules yet.")
                    .foregroundStyle(.secondary)
            }
            ForEach($rules) { $rule in
                TimeRuleRow(store: store, rule: $rule) {
                    rules.removeAll { $0.id == rule.id }
                }
            }
            Button("Add Rule", systemImage: "plus", action: addRule)
        } header: {
            Text("Time rules")
        } footer: {
            Text("The rule with the latest time not after now is active. No days selected means every day.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private func addRule() {
        let hour = rules.last.map { ($0.hour + 1) % 24 } ?? 8
        let slot = store.slots.first(where: \.isFilled)?.index ?? 1
        rules.append(TimeRule(hour: hour, minute: 0, slot: slot))
    }
}

private struct TimeRuleRow: View {
    let store: SlotStore
    @Binding var rule: TimeRule
    let remove: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            DatePicker("Time", selection: time, displayedComponents: .hourAndMinute)
                .labelsHidden()
                .datePickerStyle(.field)
            Image(systemName: "arrow.right")
                .foregroundStyle(.secondary)
            SlotPicker(store: store, slot: $rule.slot)
                .frame(maxWidth: 150)
            Spacer(minLength: 4)
            WeekdayToggles(weekdays: $rule.weekdays)
            Button(action: remove) {
                Image(systemName: "minus.circle.fill")
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .help("Remove rule")
        }
    }

    /// The rule's hour and minute as a Date on a fixed day, for the time picker.
    private var time: Binding<Date> {
        Binding {
            Calendar.current.date(from: DateComponents(year: 2001, month: 1, day: 1, hour: rule.hour, minute: rule.minute))
                ?? Date()
        } set: { date in
            let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
            rule.hour = parts.hour ?? rule.hour
            rule.minute = parts.minute ?? rule.minute
        }
    }
}

private struct SlotPicker: View {
    let store: SlotStore
    @Binding var slot: Int

    var body: some View {
        Picker("Slot", selection: $slot) {
            ForEach(store.slots) { item in
                Text(item.isFilled ? "\(item.index)  \(item.displayName)" : "\(item.index)  \(item.displayName) (empty)")
                    .tag(item.index)
            }
        }
        .labelsHidden()
    }
}

/// Seven small toggles, Sunday first (Calendar weekday numbers 1…7).
private struct WeekdayToggles: View {
    @Binding var weekdays: [Int]
    private static let names = ["Su", "Mo", "Tu", "We", "Th", "Fr", "Sa"]

    var body: some View {
        HStack(spacing: 2) {
            ForEach(1...7, id: \.self) { day in
                Toggle(Self.names[day - 1], isOn: binding(for: day))
                    .toggleStyle(.button)
                    .controlSize(.small)
            }
        }
        .help("No days selected means every day")
    }

    private func binding(for day: Int) -> Binding<Bool> {
        Binding {
            weekdays.contains(day)
        } set: { on in
            var days = Set(weekdays)
            if on { days.insert(day) } else { days.remove(day) }
            weekdays = TimeRule.normalized(Array(days))
        }
    }
}

// MARK: - Rotation

private struct RotationEditor: View {
    let store: SlotStore
    @Binding var rotation: RotationSettings

    var body: some View {
        Section("Rotation") {
            HStack {
                Text("Every")
                TextField("Minutes", value: $rotation.intervalMinutes, format: .number)
                    .labelsHidden()
                    .frame(width: 60)
                    .multilineTextAlignment(.trailing)
                Stepper("Minutes", value: $rotation.intervalMinutes, in: RotationSettings.intervalRange, step: 5)
                    .labelsHidden()
                Text("minutes")
                Spacer()
                Text("5 – 720")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Toggle("Shuffle", isOn: $rotation.shuffle)
        }
        Section {
            ForEach(store.slots) { slot in
                Toggle(isOn: binding(for: slot.index)) {
                    Text(slot.isFilled ? "\(slot.index)  \(slot.displayName)" : "\(slot.index)  \(slot.displayName) (empty)")
                }
                .toggleStyle(.checkbox)
            }
        } header: {
            Text("Slots")
        } footer: {
            Text("Empty slots are skipped.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private func binding(for index: Int) -> Binding<Bool> {
        Binding {
            rotation.slots.contains(index)
        } set: { on in
            if on { rotation.slots.append(index) } else { rotation.slots.removeAll { $0 == index } }
        }
    }
}
