# CareBell

**A little care, every day.**

CareBell is a lightweight, completely free, 100% offline native macOS personal wellness reminder app built with **Swift**, **SwiftUI**, **UserNotifications**, **AVFoundation**, **MenuBarExtra**, and **SMAppService**.

No accounts, no cloud sync, no subscriptions, no telemetry, and no Electron/web wrappers.

## Features

- **Sleep Reminder**: Daily bedtime schedule with weekday repetition, custom message, selectable sound & volume, snooze, and dismiss.
- **Wake-up Alarms**: Multiple repeating alarms, configurable snooze duration, looping audible playback (`AVAudioPlayer`), stop/snooze controls, and missed-alarm detection on app relaunch.
- **Water Reminder**: Custom interval, active hours, quiet-hours suppression, notification sound, snooze, and "Mark Done" daily hydration counter.
- **Walking Reminder**: Custom movement interval, active hours, friendly prompt presets, sound, snooze, and dismiss.
- **Break Reminder**: Screen-break interval, active hours, gentle sounds, snooze, and dismiss.
- **Sounds & Audio**: 5 synthesized offline `.wav` tones (`Gentle Chime`, `Morning Bell`, `Soft Brook`, `Forest Harp`, `Crisp Pulse`) with live preview and master volume.
- **Menu Bar Integration**: Persistent `MenuBarExtra` popover showing the next upcoming reminder, quick toggles for all 5 routines, active alarm controls, and "Open CareBell" / "Quit" actions. CareBell continues running in the menu bar when the main window is closed.
- **Settings**: Launch at Login (`SMAppService`), global notifications toggle, master sound toggle & volume, Quiet Hours, default snooze/interval, appearance (`System` / `Light` / `Dark`), and Reset to Defaults.

## Architecture

```
CareBell/
  Package.swift
  Resources/Info.plist
  Sources/
    CareBellCore/
      Models/          # Codable state, schedules, quiet hours, alarms
      Core/            # ScheduleManager, PersistenceStore, SoundManager, NotificationManager, LaunchAtLoginManager, ReminderEngine
      Resources/Sounds/# Bundled synthesized WAV wellness chimes
    CareBell/
      App/             # CareBellApp, AppDelegate, NavigationSplitView
      Theme/           # Warm Ivory & Sage-Green adaptive light/dark theme + shared controls
      Features/        # Dashboard, Sleep, WakeUp, Water, Walking, Breaks, Sounds, Settings
      MenuBar/         # MenuBarContentView
  Tests/
    CareBellCoreTests/ # Automated scheduling, DST/timezone, persistence, audio & engine tests
  scripts/
    generate-sounds.swift
    generate-icon.swift
    build-app.sh
```

## Build & Run

Requires macOS 13.0+ and Swift 6 / Xcode Command Line Tools.

### Run Automated Tests
```bash
swift test --disable-sandbox
```

### Build `.app` Bundle
```bash
./scripts/build-app.sh
open build/CareBell.app
```

The signed (ad-hoc) application bundle is written to `build/CareBell.app`, with local state stored in `~/Library/Application Support/CareBell/carebell-state.json`.

## Permissions

- **Notifications**: Requested on first launch (or via Dashboard / Settings) using `UNUserNotificationCenter`. If denied, CareBell surfaces a clear status banner and direct link to macOS System Settings -> Notifications.
- **Login Items (`SMAppService`)**: Available when running from the `CareBell.app` bundle.

## Known Limitations (Honest macOS Constraints)

- **Mac Sleep / Power Off**: A standard macOS user application **cannot** wake a sleeping or powered-off Mac to guarantee audio alarm playback or background execution. Alarms ring reliably when your Mac is awake and CareBell is running (including in the menu bar with the main window closed). If an alarm time passes while the Mac is asleep or the app is closed, CareBell detects and displays it as a **Missed Wake-up Alarm** on next launch/wake.
- **Unsigned / Unbundled Execution**: `UNUserNotificationCenter` and `SMAppService` require running the bundled `build/CareBell.app` (rather than raw `swift run`).

## License

MIT — see [LICENSE](LICENSE).
