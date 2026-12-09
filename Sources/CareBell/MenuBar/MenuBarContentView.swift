import AppKit
import CareBellCore
import SwiftUI

struct MenuBarContentView: View {
    @ObservedObject var engine: ReminderEngine
    var onOpenMainWindow: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: "bell.badge.fill")
                    .font(.title3)
                    .foregroundStyle(CareBellTheme.sageAccent)
                    .frame(width: 32, height: 32)
                    .background(CareBellTheme.sageSoft)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                VStack(alignment: .leading, spacing: 1) {
                    Text("CareBell")
                        .font(.headline)
                    Text("A little care, every day.")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Text("\(engine.activeReminderCategoryCount)/5")
                    .font(.caption.monospacedDigit().weight(.semibold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(CareBellTheme.subtleSurface)
                    .clipShape(Capsule())
            }

            if let ringing = engine.ringingAlarm {
                VStack(alignment: .leading, spacing: 8) {
                    Label("\(ringing.label) Ringing", systemImage: "alarm.waves.left.and.right.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(CareBellTheme.warmAmber)
                    HStack {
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
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(CareBellTheme.warmAmber.opacity(0.14))
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("NEXT UPCOMING")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                if let next = engine.nextOccurrence {
                    HStack {
                        Image(systemName: next.type.systemImage)
                            .foregroundStyle(CareBellTheme.sageAccent)
                        Text(next.title)
                            .font(.subheadline.weight(.medium))
                        Spacer()
                        Text(next.fireDate, style: .time)
                            .font(.subheadline.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                } else {
                    Text("No reminders upcoming")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CareBellTheme.subtleSurface)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

            Divider()

            VStack(spacing: 6) {
                quickToggle("Sleep", icon: ReminderType.sleep.systemImage, isOn: Binding(
                    get: { engine.data.sleep.isEnabled },
                    set: { engine.data.sleep.isEnabled = $0; engine.commitChanges() }
                ))
                quickToggle("Wake-up", icon: ReminderType.wakeup.systemImage, isOn: Binding(
                    get: { engine.data.alarms.contains(where: \.isEnabled) },
                    set: { val in
                        if engine.data.alarms.isEmpty && val {
                            engine.addWakeUpAlarm()
                        } else {
                            for idx in engine.data.alarms.indices {
                                engine.data.alarms[idx].isEnabled = val
                            }
                        }
                        engine.commitChanges()
                    }
                ))
                HStack {
                    quickToggle("Water", icon: ReminderType.water.systemImage, isOn: Binding(
                        get: { engine.data.water.isEnabled },
                        set: { engine.data.water.isEnabled = $0; engine.commitChanges() }
                    ))
                    Button("Done") {
                        engine.markWaterDone()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
                quickToggle("Walking", icon: ReminderType.walking.systemImage, isOn: Binding(
                    get: { engine.data.walking.isEnabled },
                    set: { engine.data.walking.isEnabled = $0; engine.commitChanges() }
                ))
                quickToggle("Breaks", icon: ReminderType.breaks.systemImage, isOn: Binding(
                    get: { engine.data.breaks.isEnabled },
                    set: { engine.data.breaks.isEnabled = $0; engine.commitChanges() }
                ))
            }

            Divider()

            HStack {
                Button {
                    onOpenMainWindow()
                } label: {
                    Label("Open CareBell", systemImage: "macwindow")
                }
                .buttonStyle(.borderedProminent)
                .tint(CareBellTheme.sageAccent)

                Spacer()

                Button("Quit") {
                    NSApplication.shared.terminate(nil)
                }
                .buttonStyle(.bordered)
            }
        }
        .padding(14)
        .frame(width: 290)
    }

    private func quickToggle(_ title: String, icon: String, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            Label(title, systemImage: icon)
                .font(.subheadline)
        }
        .toggleStyle(.switch)
        .controlSize(.small)
        .tint(CareBellTheme.sageAccent)
    }
}
