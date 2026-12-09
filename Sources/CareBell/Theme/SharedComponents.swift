import CareBellCore
import SwiftUI

struct CareCard<Content: View>: View {
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        content
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CareBellTheme.cardSurface)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(CareBellTheme.cardBorder, lineWidth: 1)
            )
    }
}

struct SectionHeaderView: View {
    let title: String
    let subtitle: String
    let systemImage: String
    @Binding var isEnabled: Bool
    var onToggle: () -> Void

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: systemImage)
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(isEnabled ? CareBellTheme.sageAccent : .secondary)
                .frame(width: 44, height: 44)
                .background(isEnabled ? CareBellTheme.sageSoft : CareBellTheme.subtleSurface)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.title2.weight(.semibold))
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Toggle(isOn: Binding(
                get: { isEnabled },
                set: { newVal in
                    isEnabled = newVal
                    onToggle()
                }
            )) {
                Text(isEnabled ? "Active" : "Paused")
                    .font(.subheadline.weight(.medium))
            }
            .toggleStyle(.switch)
            .tint(CareBellTheme.sageAccent)
        }
    }
}

struct WeekdaySelectorView: View {
    @Binding var selectedDays: Set<Weekday>
    var onChange: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            ForEach(Weekday.allCases) { day in
                let isSelected = selectedDays.contains(day)
                Button {
                    if isSelected {
                        if selectedDays.count > 1 {
                            selectedDays.remove(day)
                        }
                    } else {
                        selectedDays.insert(day)
                    }
                    onChange()
                } label: {
                    Text(day.shortName)
                        .font(.caption.weight(.semibold))
                        .frame(minWidth: 36, minHeight: 28)
                        .background(isSelected ? CareBellTheme.sageAccent : CareBellTheme.subtleSurface)
                        .foregroundStyle(isSelected ? Color.white : Color.primary)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
    }
}

struct TimeOfDayPickerRow: View {
    let label: String
    @Binding var timeOfDay: TimeOfDay
    var onChange: () -> Void

    private var dateBinding: Binding<Date> {
        Binding(
            get: { timeOfDay.toDate(on: Date(), calendar: .current) },
            set: { newDate in
                timeOfDay = TimeOfDay.from(date: newDate, calendar: .current)
                onChange()
            }
        )
    }

    var body: some View {
        HStack {
            Text(label)
                .font(.body)
            Spacer()
            DatePicker("", selection: dateBinding, displayedComponents: .hourAndMinute)
                .labelsHidden()
                .datePickerStyle(.stepperField)
        }
    }
}

struct SoundPickerSection: View {
    @ObservedObject var engine: ReminderEngine
    @Binding var sound: SoundChoice
    @Binding var volume: Double
    var onChange: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Reminder Sound")
                Spacer()
                Picker("", selection: Binding(
                    get: { sound },
                    set: { newVal in
                        sound = newVal
                        onChange()
                    }
                )) {
                    ForEach(SoundChoice.allCases) { item in
                        Text(item.displayName).tag(item)
                    }
                }
                .labelsHidden()
                .frame(width: 180)

                Button {
                    if engine.soundManager.isPlaying && engine.soundManager.currentlyPlayingSound == sound {
                        engine.soundManager.stop()
                    } else {
                        engine.previewSound(sound, volume: volume)
                    }
                } label: {
                    Label(
                        engine.soundManager.isPlaying && engine.soundManager.currentlyPlayingSound == sound ? "Stop" : "Preview",
                        systemImage: engine.soundManager.isPlaying && engine.soundManager.currentlyPlayingSound == sound ? "stop.fill" : "play.fill"
                    )
                }
                .buttonStyle(.bordered)
            }

            HStack(spacing: 12) {
                Text("Volume")
                Spacer()
                Image(systemName: "speaker.fill")
                    .foregroundStyle(.secondary)
                Slider(value: Binding(
                    get: { volume },
                    set: { newVal in
                        volume = newVal
                        engine.soundManager.updateVolume(newVal * engine.data.general.masterVolume)
                    }
                ), in: 0.0...1.0, onEditingChanged: { editing in
                    if !editing { onChange() }
                })
                .frame(width: 180)
                .tint(CareBellTheme.sageAccent)
                Text("\(Int(volume * 100))%")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .frame(width: 36, alignment: .trailing)
            }
        }
    }
}

struct IntervalReminderEditorView: View {
    @ObservedObject var engine: ReminderEngine
    let type: ReminderType
    let title: String
    let subtitle: String
    let intervalPresets: [Int]
    let showsMarkDone: Bool
    @Binding var config: IntervalReminderConfig

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                CareCard {
                    SectionHeaderView(
                        title: title,
                        subtitle: subtitle,
                        systemImage: type.systemImage,
                        isEnabled: $config.isEnabled,
                        onToggle: { engine.commitChanges() }
                    )
                }

                CareCard {
                    VStack(alignment: .leading, spacing: 14) {
                        Text("Schedule & Interval")
                            .font(.headline)

                        HStack {
                            Text("Repeat Every")
                            Spacer()
                            Stepper(
                                value: Binding(
                                    get: { config.intervalMinutes },
                                    set: { val in
                                        config.intervalMinutes = val
                                        engine.commitChanges()
                                    }
                                ),
                                in: 5...360,
                                step: 5
                            ) {
                                Text("\(config.intervalMinutes) min")
                                    .font(.body.monospacedDigit())
                            }
                        }

                        HStack(spacing: 8) {
                            Text("Quick Presets")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Spacer()
                            ForEach(intervalPresets, id: \.self) { mins in
                                Button("\(mins)m") {
                                    config.intervalMinutes = mins
                                    engine.commitChanges()
                                }
                                .buttonStyle(.bordered)
                                .tint(config.intervalMinutes == mins ? CareBellTheme.sageAccent : .secondary)
                            }
                        }

                        Divider()

                        TimeOfDayPickerRow(label: "Active From", timeOfDay: $config.activeStart) {
                            engine.commitChanges()
                        }
                        TimeOfDayPickerRow(label: "Active Until", timeOfDay: $config.activeEnd) {
                            engine.commitChanges()
                        }

                        Toggle(isOn: Binding(
                            get: { config.respectQuietHours },
                            set: { val in
                                config.respectQuietHours = val
                                engine.commitChanges()
                            }
                        )) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Pause During Quiet Hours")
                                Text("Suppresses reminders when Quiet Hours (\(engine.data.general.quietHours.start.formattedString) – \(engine.data.general.quietHours.end.formattedString)) are active.")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .tint(CareBellTheme.sageAccent)
                    }
                }

                CareCard {
                    VStack(alignment: .leading, spacing: 14) {
                        Text("Message & Audio")
                            .font(.headline)

                        TextField("Reminder message", text: $config.message)
                            .textFieldStyle(.roundedBorder)
                            .onSubmit { engine.commitChanges() }

                        SoundPickerSection(engine: engine, sound: $config.sound, volume: $config.volume) {
                            engine.commitChanges()
                        }
                    }
                }

                CareCard {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("Quick Controls")
                                .font(.headline)
                            Spacer()
                            if type == .water {
                                Label("\(config.completedTodayCount) logged today", systemImage: "checkmark.seal.fill")
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(CareBellTheme.sageAccent)
                            }
                        }

                        HStack(spacing: 10) {
                            if showsMarkDone {
                                Button {
                                    engine.markWaterDone()
                                } label: {
                                    Label("Mark as Done", systemImage: "checkmark.circle.fill")
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(CareBellTheme.sageAccent)
                            } else {
                                Button {
                                    engine.dismiss(type: type)
                                } label: {
                                    Label("Dismiss Current", systemImage: "checkmark.circle")
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(CareBellTheme.sageAccent)
                            }

                            Button {
                                engine.snooze(type: type)
                            } label: {
                                Label("Snooze (\(engine.data.general.defaultSnoozeMinutes)m)", systemImage: "clock.arrow.circlepath")
                            }
                            .buttonStyle(.bordered)

                            Spacer()

                            Button {
                                Task { await engine.sendTestNotification(for: type) }
                            } label: {
                                Label("Test Reminder", systemImage: "bell.badge")
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                }
            }
            .padding(24)
        }
        .background(CareBellTheme.warmIvoryBackground)
    }
}
