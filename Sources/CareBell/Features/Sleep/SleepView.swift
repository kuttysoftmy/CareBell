import CareBellCore
import SwiftUI

struct SleepView: View {
    @ObservedObject var engine: ReminderEngine

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                CareCard {
                    SectionHeaderView(
                        title: "Sleep Reminder",
                        subtitle: "Wind down at a consistent bedtime each evening.",
                        systemImage: ReminderType.sleep.systemImage,
                        isEnabled: $engine.data.sleep.isEnabled,
                        onToggle: { engine.commitChanges() }
                    )
                }

                CareCard {
                    VStack(alignment: .leading, spacing: 14) {
                        Text("Bedtime Schedule")
                            .font(.headline)

                        TimeOfDayPickerRow(label: "Daily Bedtime", timeOfDay: $engine.data.sleep.bedtime) {
                            engine.commitChanges()
                        }

                        VStack(alignment: .leading, spacing: 8) {
                            Text("Repeat Days")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            WeekdaySelectorView(selectedDays: $engine.data.sleep.repeatDays) {
                                engine.commitChanges()
                            }
                        }
                    }
                }

                CareCard {
                    VStack(alignment: .leading, spacing: 14) {
                        Text("Message & Sound")
                            .font(.headline)

                        TextField("Custom bedtime message", text: $engine.data.sleep.message)
                            .textFieldStyle(.roundedBorder)
                            .onSubmit { engine.commitChanges() }

                        SoundPickerSection(
                            engine: engine,
                            sound: $engine.data.sleep.sound,
                            volume: $engine.data.sleep.volume
                        ) {
                            engine.commitChanges()
                        }
                    }
                }

                CareCard {
                    HStack(spacing: 10) {
                        Button {
                            engine.dismiss(type: .sleep)
                        } label: {
                            Label("Dismiss", systemImage: "checkmark.circle")
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(CareBellTheme.sageAccent)

                        Button {
                            engine.snooze(type: .sleep)
                        } label: {
                            Label("Snooze (\(engine.data.general.defaultSnoozeMinutes)m)", systemImage: "clock.arrow.circlepath")
                        }
                        .buttonStyle(.bordered)

                        Spacer()

                        Button {
                            Task { await engine.sendTestNotification(for: .sleep) }
                        } label: {
                            Label("Test Bedtime Alert", systemImage: "bell.badge")
                        }
                        .buttonStyle(.bordered)
                    }
                }
            }
            .padding(24)
        }
        .background(CareBellTheme.warmIvoryBackground)
    }
}
