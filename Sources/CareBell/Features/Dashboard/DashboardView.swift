import AppKit
import CareBellCore
import SwiftUI

struct DashboardView: View {
    @ObservedObject var engine: ReminderEngine
    var onNavigate: (SidebarSection) -> Void

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: engine.currentTime)
        switch hour {
        case 5..<12: return "Good morning"
        case 12..<17: return "Good afternoon"
        case 17..<22: return "Good evening"
        default: return "Wind down gently"
        }
    }

    private var formattedClock: String {
        engine.currentTime.formatted(date: .omitted, time: .shortened)
    }

    private var formattedDate: String {
        engine.currentTime.formatted(date: .complete, time: .omitted)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                headerSection

                if let ringing = engine.ringingAlarm {
                    ringingBanner(alarm: ringing)
                }

                if let alert = engine.activeAlertOccurrence {
                    activeAlertBanner(alert)
                }

                if !engine.data.missedAlarms.isEmpty {
                    missedAlarmsBanner
                }

                if engine.notificationPermission == .denied || engine.notificationPermission == .unknown {
                    permissionBanner
                }

                if let status = engine.statusBanner {
                    HStack {
                        Image(systemName: "info.circle.fill")
                            .foregroundStyle(CareBellTheme.sageAccent)
                        Text(status)
                            .font(.subheadline)
                        Spacer()
                    }
                    .padding(12)
                    .background(CareBellTheme.sageSoft)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }

                summaryRow
                quickStatusCard
                todayScheduleCard
            }
            .padding(24)
        }
        .background(CareBellTheme.warmIvoryBackground)
    }

    private var headerSection: some View {
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 4) {
                Text(greeting)
                    .font(.largeTitle.weight(.bold))
                Text("\(formattedDate) · A little care, every day.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text(formattedClock)
                .font(.system(size: 32, weight: .semibold, design: .rounded).monospacedDigit())
                .foregroundStyle(CareBellTheme.sageAccent)
        }
    }

    private func ringingBanner(alarm: WakeUpAlarm) -> some View {
        CareCard {
            HStack(spacing: 14) {
                Image(systemName: "alarm.waves.left.and.right.fill")
                    .font(.title)
                    .foregroundStyle(CareBellTheme.warmAmber)
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(alarm.label) is Ringing")
                        .font(.headline)
                    Text("Scheduled for \(alarm.time.formattedString)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("Snooze \(alarm.snoozeMinutes)m") {
                    engine.snoozeRingingAlarm()
                }
                .buttonStyle(.bordered)

                Button("Stop Alarm") {
                    engine.stopRingingAlarm()
                }
                .buttonStyle(.borderedProminent)
                .tint(CareBellTheme.warmAmber)
            }
        }
    }

    private func activeAlertBanner(_ occ: ScheduledOccurrence) -> some View {
        CareCard {
            HStack(spacing: 14) {
                Image(systemName: occ.type.systemImage)
                    .font(.title2)
                    .foregroundStyle(CareBellTheme.sageAccent)
                VStack(alignment: .leading, spacing: 2) {
                    Text(occ.title)
                        .font(.headline)
                    Text(occ.message)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("Snooze") {
                    engine.snooze(type: occ.type, alarmID: occ.alarmID)
                }
                .buttonStyle(.bordered)
                if occ.type == .water {
                    Button("Mark Done") {
                        engine.markWaterDone()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(CareBellTheme.sageAccent)
                } else {
                    Button("Dismiss") {
                        engine.dismiss(type: occ.type, alarmID: occ.alarmID)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(CareBellTheme.sageAccent)
                }
            }
        }
    }

    private var missedAlarmsBanner: some View {
        CareCard {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Label("Missed Wake-up Alarm Detected", systemImage: "exclamationmark.triangle.fill")
                        .font(.headline)
                        .foregroundStyle(CareBellTheme.warmAmber)
                    Spacer()
                    Button("Clear") {
                        engine.dismissMissedAlarms()
                    }
                    .buttonStyle(.bordered)
                }
                ForEach(engine.data.missedAlarms) { item in
                    Text("• \(item.label) was scheduled at \(item.scheduledTime.formatted(date: .abbreviated, time: .shortened)) while CareBell was closed or the Mac was asleep.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var permissionBanner: some View {
        CareCard {
            HStack {
                Image(systemName: "bell.slash.fill")
                    .foregroundStyle(CareBellTheme.warmAmber)
                VStack(alignment: .leading, spacing: 2) {
                    Text(engine.notificationPermission == .denied ? "Notifications Are Disabled" : "Enable Notifications")
                        .font(.headline)
                    Text(engine.notificationPermission == .denied
                         ? "Allow notifications for CareBell in macOS System Settings to receive background alerts."
                         : "CareBell needs macOS notification permission to deliver scheduled wellness reminders.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if engine.notificationPermission == .denied {
                    Button("Open Settings") {
                        if let url = URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension") {
                            NSWorkspace.shared.open(url)
                        }
                    }
                    .buttonStyle(.bordered)
                } else {
                    Button("Allow Notifications") {
                        Task { await engine.requestNotificationPermission() }
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(CareBellTheme.sageAccent)
                }
            }
        }
    }

    private var summaryRow: some View {
        HStack(spacing: 14) {
            CareCard {
                VStack(alignment: .leading, spacing: 8) {
                    Label("Next Upcoming Reminder", systemImage: "clock.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(CareBellTheme.sageAccent)

                    if let next = engine.nextOccurrence {
                        Text(next.title)
                            .font(.title3.weight(.semibold))
                        HStack(spacing: 6) {
                            Text(next.fireDate, style: .time)
                                .font(.headline.monospacedDigit())
                            Text("·")
                            Text(next.fireDate, style: .relative)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    } else {
                        Text("All Quiet")
                            .font(.title3.weight(.semibold))
                        Text(engine.data.general.globalNotificationsEnabled
                             ? "No upcoming reminders scheduled right now."
                             : "Global notifications are paused.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            CareCard {
                VStack(alignment: .leading, spacing: 8) {
                    Label("Active Wellness Routines", systemImage: "heart.text.square.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(CareBellTheme.sageAccent)

                    Text("\(engine.activeReminderCategoryCount) of 5 Active")
                        .font(.title3.weight(.semibold))

                    HStack(spacing: 12) {
                        Text("Water today: \(engine.data.water.completedTodayCount)")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Text("·")
                            .foregroundStyle(.secondary)
                        Text("Notifications: \(engine.data.general.globalNotificationsEnabled ? "On" : "Paused")")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    private var quickStatusCard: some View {
        CareCard {
            VStack(alignment: .leading, spacing: 12) {
                Text("Routines & Quick Toggles")
                    .font(.headline)

                reminderRow(
                    title: "Sleep Reminder",
                    detail: "Bedtime \(engine.data.sleep.bedtime.formattedString)",
                    systemImage: ReminderType.sleep.systemImage,
                    isOn: Binding(
                        get: { engine.data.sleep.isEnabled },
                        set: { engine.data.sleep.isEnabled = $0; engine.commitChanges() }
                    ),
                    section: .sleep
                )
                Divider()
                reminderRow(
                    title: "Wake-up Alarms",
                    detail: wakeSummaryText,
                    systemImage: ReminderType.wakeup.systemImage,
                    isOn: Binding(
                        get: { engine.data.alarms.contains(where: \.isEnabled) },
                        set: { newVal in
                            if !engine.data.alarms.isEmpty {
                                for idx in engine.data.alarms.indices {
                                    engine.data.alarms[idx].isEnabled = newVal
                                }
                            } else if newVal {
                                engine.addWakeUpAlarm()
                            }
                            engine.commitChanges()
                        }
                    ),
                    section: .wakeup
                )
                Divider()
                reminderRow(
                    title: "Water Reminder",
                    detail: "Every \(engine.data.water.intervalMinutes) min · \(engine.data.water.activeStart.formattedString) – \(engine.data.water.activeEnd.formattedString)",
                    systemImage: ReminderType.water.systemImage,
                    isOn: Binding(
                        get: { engine.data.water.isEnabled },
                        set: { engine.data.water.isEnabled = $0; engine.commitChanges() }
                    ),
                    section: .water
                )
                Divider()
                reminderRow(
                    title: "Walking Reminder",
                    detail: "Every \(engine.data.walking.intervalMinutes) min · \(engine.data.walking.activeStart.formattedString) – \(engine.data.walking.activeEnd.formattedString)",
                    systemImage: ReminderType.walking.systemImage,
                    isOn: Binding(
                        get: { engine.data.walking.isEnabled },
                        set: { engine.data.walking.isEnabled = $0; engine.commitChanges() }
                    ),
                    section: .walking
                )
                Divider()
                reminderRow(
                    title: "Break Reminder",
                    detail: "Every \(engine.data.breaks.intervalMinutes) min · \(engine.data.breaks.activeStart.formattedString) – \(engine.data.breaks.activeEnd.formattedString)",
                    systemImage: ReminderType.breaks.systemImage,
                    isOn: Binding(
                        get: { engine.data.breaks.isEnabled },
                        set: { engine.data.breaks.isEnabled = $0; engine.commitChanges() }
                    ),
                    section: .breaks
                )
            }
        }
    }

    private var wakeSummaryText: String {
        let active = engine.data.alarms.filter(\.isEnabled)
        if active.isEmpty {
            return "\(engine.data.alarms.count) configured (all off)"
        }
        return "\(active.count) active · next \(active.map(\.time).min()?.formattedString ?? "")"
    }

    private func reminderRow(
        title: String,
        detail: String,
        systemImage: String,
        isOn: Binding<Bool>,
        section: SidebarSection
    ) -> some View {
        HStack(spacing: 12) {
            Image(systemName: systemImage)
                .frame(width: 28, height: 28)
                .foregroundStyle(isOn.wrappedValue ? CareBellTheme.sageAccent : .secondary)
                .background(isOn.wrappedValue ? CareBellTheme.sageSoft : CareBellTheme.subtleSurface)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.body.weight(.medium))
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Button("Configure") {
                onNavigate(section)
            }
            .buttonStyle(.borderless)
            .foregroundStyle(CareBellTheme.sageAccent)

            Toggle("", isOn: isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .tint(CareBellTheme.sageAccent)
        }
    }

    private var todayScheduleCard: some View {
        CareCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Today's Remaining Schedule")
                        .font(.headline)
                    Spacer()
                    Text("\(engine.todaySchedule.count) upcoming")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                if engine.todaySchedule.isEmpty {
                    Text("No more reminders remaining for today.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 6)
                } else {
                    ForEach(engine.todaySchedule.prefix(10)) { occ in
                        HStack(spacing: 12) {
                            Image(systemName: occ.type.systemImage)
                                .foregroundStyle(CareBellTheme.sageAccent)
                                .frame(width: 20)
                            Text(occ.fireDate, style: .time)
                                .font(.subheadline.monospacedDigit().weight(.medium))
                                .frame(width: 72, alignment: .leading)
                            Text(occ.title)
                                .font(.subheadline)
                            if occ.isSnoozed {
                                Text("Snoozed")
                                    .font(.caption2.weight(.semibold))
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(CareBellTheme.warmAmber.opacity(0.2))
                                    .clipShape(Capsule())
                            }
                            Spacer()
                            Text(occ.sound.displayName)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 2)
                    }
                }
            }
        }
    }
}
