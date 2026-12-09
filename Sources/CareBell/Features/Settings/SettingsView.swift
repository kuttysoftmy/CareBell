import AppKit
import CareBellCore
import SwiftUI

struct SettingsView: View {
    @ObservedObject var engine: ReminderEngine
    @State private var confirmReset = false

    private var appVersionText: String {
        let ver = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(ver) (\(build))"
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                CareCard {
                    VStack(alignment: .leading, spacing: 14) {
                        Text("General & Startup")
                            .font(.title2.weight(.semibold))

                        Toggle(isOn: Binding(
                            get: { engine.data.general.launchAtLogin },
                            set: { engine.setLaunchAtLogin($0) }
                        )) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Launch CareBell at Login")
                                Text("Uses macOS SMAppService to start quietly in the menu bar on login.")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .tint(CareBellTheme.sageAccent)

                        if let err = engine.launchAtLoginError {
                            Text(err)
                                .font(.caption)
                                .foregroundStyle(CareBellTheme.warmAmber)
                        }

                        Divider()

                        Toggle(isOn: Binding(
                            get: { engine.data.general.globalNotificationsEnabled },
                            set: { val in
                                engine.data.general.globalNotificationsEnabled = val
                                engine.commitChanges()
                            }
                        )) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Enable All Notifications")
                                Text("Master switch pausing or resuming all scheduled reminders.")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .tint(CareBellTheme.sageAccent)

                        HStack {
                            Text("Notification Permission: \(engine.notificationPermission.displayLabel)")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            Spacer()
                            Button("Refresh") {
                                Task { await engine.refreshNotificationPermission() }
                            }
                            .buttonStyle(.bordered)
                            if engine.notificationPermission == .denied {
                                Button("Open System Settings") {
                                    if let url = URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension") {
                                        NSWorkspace.shared.open(url)
                                    }
                                }
                                .buttonStyle(.bordered)
                            }
                        }
                    }
                }

                CareCard {
                    VStack(alignment: .leading, spacing: 14) {
                        Text("Audio, Quiet Hours & Defaults")
                            .font(.headline)

                        Toggle(isOn: Binding(
                            get: { engine.data.general.soundEnabled },
                            set: { val in
                                engine.data.general.soundEnabled = val
                                if !val { engine.soundManager.stop() }
                                engine.commitChanges()
                            }
                        )) {
                            Text("Sound Enabled")
                        }
                        .tint(CareBellTheme.sageAccent)

                        HStack(spacing: 12) {
                            Text("Sound Volume")
                            Spacer()
                            Slider(value: Binding(
                                get: { engine.data.general.masterVolume },
                                set: { val in
                                    engine.data.general.masterVolume = val
                                    engine.soundManager.updateVolume(val)
                                }
                            ), in: 0.0...1.0, onEditingChanged: { editing in
                                if !editing { engine.commitChanges() }
                            })
                            .frame(width: 200)
                            .tint(CareBellTheme.sageAccent)
                            Text("\(Int(engine.data.general.masterVolume * 100))%")
                                .font(.caption.monospacedDigit())
                                .frame(width: 38, alignment: .trailing)
                        }

                        Divider()

                        Toggle(isOn: Binding(
                            get: { engine.data.general.quietHours.isEnabled },
                            set: { val in
                                engine.data.general.quietHours.isEnabled = val
                                engine.commitChanges()
                            }
                        )) {
                            Text("Quiet Hours")
                        }
                        .tint(CareBellTheme.sageAccent)

                        if engine.data.general.quietHours.isEnabled {
                            TimeOfDayPickerRow(label: "Quiet Hours Start", timeOfDay: $engine.data.general.quietHours.start) {
                                engine.commitChanges()
                            }
                            TimeOfDayPickerRow(label: "Quiet Hours End", timeOfDay: $engine.data.general.quietHours.end) {
                                engine.commitChanges()
                            }
                        }

                        Divider()

                        HStack {
                            Text("Default Snooze Duration")
                            Spacer()
                            Stepper(
                                value: Binding(
                                    get: { engine.data.general.defaultSnoozeMinutes },
                                    set: { val in
                                        engine.data.general.defaultSnoozeMinutes = val
                                        engine.commitChanges()
                                    }
                                ),
                                in: 1...60
                            ) {
                                Text("\(engine.data.general.defaultSnoozeMinutes) min")
                                    .font(.body.monospacedDigit())
                            }
                        }

                        HStack {
                            Text("Default Reminder Interval")
                            Spacer()
                            Stepper(
                                value: Binding(
                                    get: { engine.data.general.defaultIntervalMinutes },
                                    set: { val in
                                        engine.data.general.defaultIntervalMinutes = val
                                        engine.commitChanges()
                                    }
                                ),
                                in: 5...240,
                                step: 5
                            ) {
                                Text("\(engine.data.general.defaultIntervalMinutes) min")
                                    .font(.body.monospacedDigit())
                            }
                        }
                    }
                }

                CareCard {
                    VStack(alignment: .leading, spacing: 14) {
                        Text("Appearance & Data")
                            .font(.headline)

                        HStack {
                            Text("Appearance")
                            Spacer()
                            Picker("", selection: Binding(
                                get: { engine.data.general.appearanceMode },
                                set: { val in
                                    engine.data.general.appearanceMode = val
                                    engine.commitChanges(syncNotifications: false)
                                }
                            )) {
                                ForEach(AppearanceMode.allCases) { mode in
                                    Text(mode.displayName).tag(mode)
                                }
                            }
                            .pickerStyle(.segmented)
                            .frame(width: 220)
                        }

                        Divider()

                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Reset to Defaults")
                                    .font(.body.weight(.medium))
                                Text("Restores all schedules, alarms, sounds, and quiet hours.")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button("Reset Settings", role: .destructive) {
                                confirmReset = true
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                }

                CareCard {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("About CareBell")
                            .font(.headline)
                        Text("CareBell v\(appVersionText) — A little care, every day.")
                            .font(.subheadline)
                        Text("100% local, offline, and private. No accounts, no cloud sync, no telemetry or analytics.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text("Honest macOS Limitation: A standard macOS app cannot wake a sleeping or powered-off Mac for alarm playback; missed alarms are reported when CareBell is next active.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .padding(.top, 2)
                    }
                }
            }
            .padding(24)
        }
        .background(CareBellTheme.warmIvoryBackground)
        .confirmationDialog(
            "Reset all CareBell settings to defaults?",
            isPresented: $confirmReset,
            titleVisibility: .visible
        ) {
            Button("Reset to Defaults", role: .destructive) {
                engine.resetToDefaults()
            }
            Button("Cancel", role: .cancel) {}
        }
    }
}
