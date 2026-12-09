import AVFoundation
import Foundation
import Testing
@testable import CareBellCore

@MainActor
private final class MockSoundPlayer: SoundPlaying {
    var isPlaying: Bool = false
    var currentlyPlayingSound: SoundChoice?
    var playedEvents: [(SoundChoice, Double, Bool)] = []
    var stopCount: Int = 0

    func soundURL(for choice: SoundChoice) -> URL? { nil }

    func play(_ choice: SoundChoice, volume: Double) {
        isPlaying = true
        currentlyPlayingSound = choice
        playedEvents.append((choice, volume, false))
    }

    func playLoopingAlarm(_ choice: SoundChoice, volume: Double) {
        isPlaying = true
        currentlyPlayingSound = choice
        playedEvents.append((choice, volume, true))
    }

    func stop() {
        isPlaying = false
        currentlyPlayingSound = nil
        stopCount += 1
    }

    func updateVolume(_ volume: Double) {}
}

@MainActor
private final class MockNotificationScheduler: NotificationScheduling {
    var permissionState: NotificationPermissionState = .authorized
    var onAction: (@MainActor (NotificationActionEvent) -> Void)?
    var syncedBatches: [[ScheduledOccurrence]] = []
    var clearedCount: Int = 0

    func configure() {}
    func requestAuthorization() async -> NotificationPermissionState { permissionState }
    func refreshAuthorizationStatus() async -> NotificationPermissionState { permissionState }

    func sync(occurrences: [ScheduledOccurrence], soundEnabled: Bool) async {
        syncedBatches.append(occurrences)
    }

    func sendTestNotification(
        type: ReminderType,
        title: String,
        body: String,
        sound: SoundChoice?,
        soundEnabled: Bool
    ) async -> Bool {
        permissionState == .authorized
    }

    func clearAllPending() async {
        clearedCount += 1
    }
}

@MainActor
private final class MockLaunchManager: LaunchAtLoginManaging {
    var isEnabled: Bool = false
    func setEnabled(_ enabled: Bool) -> Result<Bool, Error> {
        isEnabled = enabled
        return .success(enabled)
    }
}

@Suite("CareBell Core Scheduling, Audio & Persistence Tests")
struct CareBellTests {
    private func makeUTCDate(
        _ year: Int,
        _ month: Int,
        _ day: Int,
        _ hour: Int,
        _ minute: Int,
        timeZone: TimeZone = TimeZone(secondsFromGMT: 0)!
    ) -> (Date, Calendar) {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let comps = DateComponents(year: year, month: month, day: day, hour: hour, minute: minute, second: 0)
        return (cal.date(from: comps)!, cal)
    }

    @Test("Interval reminder calculations respect active hours")
    func intervalReminderCalculations() {
        let scheduler = ScheduleManager()
        let (now, cal) = makeUTCDate(2026, 12, 9, 10, 0)
        let config = IntervalReminderConfig(
            isEnabled: true,
            intervalMinutes: 45,
            activeStart: TimeOfDay(hour: 9, minute: 0),
            activeEnd: TimeOfDay(hour: 18, minute: 0),
            sound: .softBrook,
            message: "Drink water",
            respectQuietHours: false
        )
        let occ = scheduler.nextIntervalOccurrence(config: config, quietHours: QuietHours(isEnabled: false), after: now, calendar: cal)
        #expect(occ != nil)
        #expect(occ?.date == now.addingTimeInterval(45 * 60))
        #expect(occ?.isSnoozed == false)
    }

    @Test("Daily and weekday scheduling skips weekends")
    func dailyAndWeekdayScheduling() {
        let scheduler = ScheduleManager()
        // 2026-12-11 is Friday, 08:00 AM
        let (fridayMorning, cal) = makeUTCDate(2026, 12, 11, 8, 0)
        let occ = scheduler.nextTimeOfDayOccurrence(
            time: TimeOfDay(hour: 7, minute: 0),
            repeatDays: Weekday.weekdays,
            snoozedUntil: nil,
            after: fridayMorning,
            calendar: cal
        )
        #expect(occ != nil)
        let comps = cal.dateComponents([.year, .month, .day, .hour, .minute], from: occ!.date)
        #expect(comps.year == 2026)
        #expect(comps.month == 12)
        #expect(comps.day == 14)
        #expect(comps.hour == 7)
        #expect(comps.minute == 0)
    }

    @Test("Quiet hours suppression works across midnight")
    func quietHoursSuppressionAcrossMidnight() {
        let scheduler = ScheduleManager()
        let (lateEvening, cal) = makeUTCDate(2026, 12, 9, 22, 15)
        let quiet = QuietHours(isEnabled: true, start: TimeOfDay(hour: 22, minute: 30), end: TimeOfDay(hour: 7, minute: 0))

        let config = IntervalReminderConfig(
            isEnabled: true,
            intervalMinutes: 60,
            activeStart: TimeOfDay(hour: 7, minute: 0),
            activeEnd: TimeOfDay(hour: 23, minute: 30),
            sound: .softBrook,
            message: "Water",
            respectQuietHours: true
        )
        let occ = scheduler.nextIntervalOccurrence(config: config, quietHours: quiet, after: lateEvening, calendar: cal)
        #expect(occ != nil)
        #expect(!quiet.contains(date: occ!.date, calendar: cal))
        #expect(cal.component(.hour, from: occ!.date) >= 7)
    }

    @Test("Snooze calculation overrides next occurrence")
    func snoozeCalculations() {
        let scheduler = ScheduleManager()
        let (now, cal) = makeUTCDate(2026, 12, 9, 7, 0)
        let snoozeUntil = scheduler.snoozeDate(from: now, minutes: 10)
        let occ = scheduler.nextTimeOfDayOccurrence(
            time: TimeOfDay(hour: 7, minute: 0),
            repeatDays: Weekday.allDays,
            snoozedUntil: snoozeUntil,
            after: now,
            calendar: cal
        )
        #expect(occ?.date == now.addingTimeInterval(600))
        #expect(occ?.isSnoozed == true)
    }

    @Test("Duplicate scheduling prevention enforces unique identifiers")
    func duplicateSchedulingPrevention() {
        let scheduler = ScheduleManager()
        let (now, cal) = makeUTCDate(2026, 12, 9, 10, 0)
        var data = CareBellStoreData()
        let alarmA = WakeUpAlarm(label: "A", isEnabled: true, time: TimeOfDay(hour: 7, minute: 0), repeatDays: Weekday.allDays)
        data.alarms = [alarmA, alarmA]
        let occurrences = scheduler.upcomingOccurrences(from: data, now: now, calendar: cal)
        let ids = occurrences.map(\.id)
        #expect(ids.count == Set(ids).count)
    }

    @Test("Timezone and DST spring-forward transitions preserve local wall-clock time")
    func timezoneAndDaylightSavingTransitions() {
        let scheduler = ScheduleManager()
        let nyTZ = TimeZone(identifier: "America/New_York")!
        let (beforeDST, nyCal) = makeUTCDate(2026, 3, 7, 23, 30, timeZone: nyTZ)
        let occ = scheduler.nextTimeOfDayOccurrence(
            time: TimeOfDay(hour: 7, minute: 0),
            repeatDays: Weekday.allDays,
            snoozedUntil: nil,
            after: beforeDST,
            calendar: nyCal
        )
        #expect(occ != nil)
        let comps = nyCal.dateComponents([.month, .day, .hour, .minute], from: occ!.date)
        #expect(comps.month == 3)
        #expect(comps.day == 8)
        #expect(comps.hour == 7)
        #expect(comps.minute == 0)

        let istTZ = TimeZone(identifier: "Asia/Kolkata")!
        var istCal = Calendar(identifier: .gregorian)
        istCal.timeZone = istTZ
        let istOcc = scheduler.nextTimeOfDayOccurrence(
            time: TimeOfDay(hour: 7, minute: 0),
            repeatDays: Weekday.allDays,
            snoozedUntil: nil,
            after: beforeDST,
            calendar: istCal
        )
        #expect(istOcc != nil)
        #expect(istCal.component(.hour, from: istOcc!.date) == 7)
        #expect(occ!.date != istOcc!.date)
    }

    @Test("Persistence restoration and missed alarm detection on relaunch")
    func persistenceRestorationAndMissedAlarmDetection() throws {
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("carebell-test-\(UUID().uuidString)")
        let fileURL = tempDir.appendingPathComponent("state.json")
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let store = PersistenceStore(fileURL: fileURL)
        let (lastActive, cal) = makeUTCDate(2026, 12, 9, 6, 30)
        let (relaunchNow, _) = makeUTCDate(2026, 12, 9, 8, 15)

        var original = CareBellStoreData()
        original.sleep.bedtime = TimeOfDay(hour: 23, minute: 15)
        original.water.intervalMinutes = 40
        original.water.completedTodayCount = 3
        original.water.completedDayKey = ScheduleManager().dayKey(for: relaunchNow, calendar: cal)
        original.alarms = [
            WakeUpAlarm(label: "Early Alarm", isEnabled: true, time: TimeOfDay(hour: 7, minute: 0), repeatDays: Weekday.allDays)
        ]
        original.lastActiveAt = lastActive
        try store.save(original)

        let restored = store.load()
        #expect(restored.sleep.bedtime == TimeOfDay(hour: 23, minute: 15))
        #expect(restored.water.intervalMinutes == 40)
        #expect(restored.water.completedTodayCount == 3)

        let missed = ScheduleManager().detectMissedAlarms(
            alarms: restored.alarms,
            lastActiveAt: restored.lastActiveAt,
            now: relaunchNow,
            calendar: cal
        )
        #expect(missed.count == 1)
        #expect(missed.first?.label == "Early Alarm")
    }

    @Test("Invalid configuration values are sanitized cleanly")
    func invalidConfigurationSanitization() {
        var data = CareBellStoreData()
        data.sleep.bedtime = TimeOfDay(hour: 99, minute: -10)
        data.sleep.repeatDays = []
        data.sleep.volume = 5.0
        data.water.intervalMinutes = -20
        data.breaks.intervalMinutes = 9999
        data.general.masterVolume = -0.5
        data.general.defaultSnoozeMinutes = 0
        data.sanitize()

        #expect(data.sleep.bedtime.hour == 23)
        #expect(data.sleep.bedtime.minute == 0)
        #expect(data.sleep.repeatDays == Weekday.allDays)
        #expect(data.sleep.volume == 1.0)
        #expect(data.water.intervalMinutes == 1)
        #expect(data.breaks.intervalMinutes == 720)
        #expect(data.general.masterVolume == 0.0)
        #expect(data.general.defaultSnoozeMinutes == 1)
    }

    @Test("Bundled WAV audio assets exist and load in AVAudioPlayer")
    @MainActor
    func bundledWavAudioAssetsExistAndLoadInAVAudioPlayer() throws {
        let soundManager = SoundManager()
        for choice in SoundChoice.allCases {
            let url = soundManager.soundURL(for: choice)
            #expect(url != nil)
            if let url {
                let player = try AVAudioPlayer(contentsOf: url)
                #expect(player.duration > 0.5)
            }
        }
    }

    @Test("ReminderEngine rings wake-up alarm, snoozes, logs water, and resets cleanly")
    @MainActor
    func reminderEngineEndToEnd() async {
        final class TestClock: @unchecked Sendable {
            var now: Date
            init(_ now: Date) { self.now = now }
        }

        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("carebell-engine-\(UUID().uuidString)")
        let store = PersistenceStore(fileURL: tempDir.appendingPathComponent("state.json"))
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let (initialNow, cal) = makeUTCDate(2026, 12, 9, 6, 59)
        let clock = TestClock(initialNow)
        let soundMock = MockSoundPlayer()
        let notifMock = MockNotificationScheduler()
        let launchMock = MockLaunchManager()

        var seed = CareBellStoreData()
        seed.alarms = [WakeUpAlarm(label: "Sunrise", isEnabled: true, time: TimeOfDay(hour: 7, minute: 0), repeatDays: Weekday.allDays, snoozeMinutes: 9)]
        try? store.save(seed)

        let engine = ReminderEngine(
            store: store,
            scheduler: ScheduleManager(),
            soundManager: soundMock,
            notificationManager: notifMock,
            launchManager: launchMock,
            calendarProvider: { cal },
            dateProvider: { clock.now },
            startTicker: false
        )

        await Task.yield()
        #expect(!notifMock.syncedBatches.isEmpty)

        // Advance clock to 07:00 -> alarm rings audibly
        clock.now = makeUTCDate(2026, 12, 9, 7, 0).0
        engine.tick(now: clock.now)
        #expect(engine.ringingAlarm?.label == "Sunrise")
        #expect(soundMock.isPlaying)
        #expect(soundMock.playedEvents.last?.2 == true)

        // Snooze for 9 minutes
        engine.snoozeRingingAlarm()
        #expect(engine.ringingAlarm == nil)
        #expect(!soundMock.isPlaying)
        #expect(engine.data.alarms.first?.snoozedUntil == clock.now.addingTimeInterval(9 * 60))

        // Mark water done increments count
        let beforeWater = engine.data.water.completedTodayCount
        engine.markWaterDone()
        #expect(engine.data.water.completedTodayCount == beforeWater + 1)

        // Reset to defaults
        engine.resetToDefaults()
        #expect(engine.data.water.completedTodayCount == 0)
    }
}
