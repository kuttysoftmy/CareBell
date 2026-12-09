import CareBellCore
import SwiftUI

struct WakeUpView: View {
    @ObservedObject var engine: ReminderEngine

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                CareCard {
                    HStack(spacing: 14) {
                        Image(systemName: ReminderType.wakeup.systemImage)
                            .font(.system(size: 22, weight: .semibold))
                            .foregroundStyle(CareBellTheme.sageAccent)
                            .frame(width: 44, height: 44)
                            .background(CareBellTheme.sageSoft)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                        VStack(alignment: .leading, spacing: 2) {
                            Text("Wake-up Alarms")
                                .font(.title2.weight(.semibold))
                            Text("Multiple repeating morning alarms with audible playback and snooze.")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button {
                            engine.addWakeUpAlarm()
                        } label: {
                            Label("Add Alarm", systemImage: "plus")
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(CareBellTheme.sageAccent)
                    }
                }

                if let ringing = engine.ringingAlarm {
                    CareCard {
                        HStack(spacing: 14) {
                            Image(systemName: "alarm.waves.left.and.right.fill")
                                .font(.title)
                                .foregroundStyle(CareBellTheme.warmAmber)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(ringing.label) is Ringing")
                                    .font(.headline)
                                Text("Audible alarm playback active.")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button("Snooze \(ringing.snoozeMinutes)m") {
                                engine.snoozeRingingAlarm()
                            }
                            .buttonStyle(.bordered)
                            Button("Stop") {
                                engine.stopRingingAlarm()
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(CareBellTheme.warmAmber)
                        }
                    }
                }

                if engine.data.alarms.isEmpty {
                    CareCard {
                        VStack(spacing: 10) {
                            Text("No wake-up alarms configured.")
                                .font(.headline)
                            Button("Create Morning Alarm") {
                                engine.addWakeUpAlarm()
                            }
                            .buttonStyle(.bordered)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                    }
                } else {
                    ForEach($engine.data.alarms) { $alarm in
                        alarmCard(alarm: $alarm)
                    }
                }

                if !engine.data.missedAlarms.isEmpty {
                    CareCard {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Label("Missed Alarms History", systemImage: "clock.badge.exclamationmark")
                                    .font(.headline)
                                    .foregroundStyle(CareBellTheme.warmAmber)
                                Spacer()
                                Button("Clear History") {
                                    engine.dismissMissedAlarms()
                                }
                                .buttonStyle(.bordered)
                            }
                            ForEach(engine.data.missedAlarms) { item in
                                Text("• \(item.label) — scheduled \(item.scheduledTime.formatted(date: .abbreviated, time: .shortened))")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                CareCard {
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: "info.circle")
                            .foregroundStyle(.secondary)
                        VStack(alignment: .leading, spacing: 4) {
                            Text("macOS Sleep & Power Limitations")
                                .font(.subheadline.weight(.semibold))
                            Text("CareBell plays audible alarms reliably while your Mac is awake and CareBell is running (even with the main window closed). Standard macOS user apps cannot wake a sleeping or powered-off Mac to guarantee audio playback. If an alarm window passes while asleep or closed, CareBell flags it as a missed alarm upon relaunch.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .padding(24)
        }
        .background(CareBellTheme.warmIvoryBackground)
    }

    private func alarmCard(alarm: Binding<WakeUpAlarm>) -> some View {
        CareCard {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 12) {
                    TextField("Alarm label", text: alarm.label)
                        .textFieldStyle(.roundedBorder)
                        .font(.headline)
                        .frame(maxWidth: 240)
                        .onSubmit { engine.commitChanges() }

                    Spacer()

                    Button {
                        engine.triggerTestWakeUpAlarmPreview(alarm.wrappedValue)
                    } label: {
                        Label("Test Ring", systemImage: "bell.and.waves.left.and.right")
                    }
                    .buttonStyle(.bordered)

                    Button(role: .destructive) {
                        engine.deleteWakeUpAlarm(id: alarm.wrappedValue.id)
                    } label: {
                        Image(systemName: "trash")
                    }
                    .buttonStyle(.bordered)

                    Toggle("", isOn: Binding(
                        get: { alarm.wrappedValue.isEnabled },
                        set: { val in
                            alarm.wrappedValue.isEnabled = val
                            engine.commitChanges()
                        }
                    ))
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .tint(CareBellTheme.sageAccent)
                }

                TimeOfDayPickerRow(label: "Wake-up Time", timeOfDay: alarm.time) {
                    engine.commitChanges()
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("Repeat Weekdays")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    WeekdaySelectorView(selectedDays: alarm.repeatDays) {
                        engine.commitChanges()
                    }
                }

                HStack {
                    Text("Snooze Duration")
                    Spacer()
                    Stepper(
                        value: Binding(
                            get: { alarm.wrappedValue.snoozeMinutes },
                            set: { val in
                                alarm.wrappedValue.snoozeMinutes = val
                                engine.commitChanges()
                            }
                        ),
                        in: 1...60
                    ) {
                        Text("\(alarm.wrappedValue.snoozeMinutes) min")
                            .font(.body.monospacedDigit())
                    }
                }

                SoundPickerSection(engine: engine, sound: alarm.sound, volume: alarm.volume) {
                    engine.commitChanges()
                }

                if let snoozed = alarm.wrappedValue.snoozedUntil, snoozed > engine.currentTime {
                    HStack {
                        Label("Snoozed until \(snoozed.formatted(date: .omitted, time: .shortened))", systemImage: "clock.arrow.circlepath")
                            .font(.caption)
                            .foregroundStyle(CareBellTheme.warmAmber)
                        Spacer()
                        Button("Clear Snooze") {
                            engine.dismiss(type: .wakeup, alarmID: alarm.wrappedValue.id)
                        }
                        .buttonStyle(.borderless)
                    }
                }
            }
        }
    }
}
