import Foundation

public struct SleepReminderConfig: Codable, Equatable, Sendable {
    public var isEnabled: Bool
    public var bedtime: TimeOfDay
    public var repeatDays: Set<Weekday>
    public var sound: SoundChoice
    public var volume: Double
    public var message: String
    public var snoozedUntil: Date?

    public init(
        isEnabled: Bool = true,
        bedtime: TimeOfDay = TimeOfDay(hour: 22, minute: 30),
        repeatDays: Set<Weekday> = Weekday.allDays,
        sound: SoundChoice = .gentleChime,
        volume: Double = 0.75,
        message: String = "Time to wind down and prepare for restful sleep.",
        snoozedUntil: Date? = nil
    ) {
        self.isEnabled = isEnabled
        self.bedtime = bedtime
        self.repeatDays = repeatDays
        self.sound = sound
        self.volume = max(0.0, min(1.0, volume))
        self.message = message
        self.snoozedUntil = snoozedUntil
    }
}

public struct WakeUpAlarm: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var label: String
    public var isEnabled: Bool
    public var time: TimeOfDay
    public var repeatDays: Set<Weekday>
    public var sound: SoundChoice
    public var volume: Double
    public var snoozeMinutes: Int
    public var snoozedUntil: Date?
    public var lastFiredMinuteKey: String?

    public init(
        id: UUID = UUID(),
        label: String = "Morning Wake-up",
        isEnabled: Bool = true,
        time: TimeOfDay = TimeOfDay(hour: 7, minute: 0),
        repeatDays: Set<Weekday> = Weekday.weekdays,
        sound: SoundChoice = .morningBell,
        volume: Double = 0.85,
        snoozeMinutes: Int = 10,
        snoozedUntil: Date? = nil,
        lastFiredMinuteKey: String? = nil
    ) {
        self.id = id
        self.label = label
        self.isEnabled = isEnabled
        self.time = time
        self.repeatDays = repeatDays
        self.sound = sound
        self.volume = max(0.0, min(1.0, volume))
        self.snoozeMinutes = max(1, min(60, snoozeMinutes))
        self.snoozedUntil = snoozedUntil
        self.lastFiredMinuteKey = lastFiredMinuteKey
    }
}

public struct IntervalReminderConfig: Codable, Equatable, Sendable {
    public var isEnabled: Bool
    public var intervalMinutes: Int
    public var activeStart: TimeOfDay
    public var activeEnd: TimeOfDay
    public var sound: SoundChoice
    public var volume: Double
    public var message: String
    public var respectQuietHours: Bool
    public var snoozedUntil: Date?
    public var lastCompletedAt: Date?
    public var completedTodayCount: Int
    public var completedDayKey: String?

    public init(
        isEnabled: Bool,
        intervalMinutes: Int,
        activeStart: TimeOfDay = TimeOfDay(hour: 9, minute: 0),
        activeEnd: TimeOfDay = TimeOfDay(hour: 21, minute: 0),
        sound: SoundChoice,
        volume: Double = 0.7,
        message: String,
        respectQuietHours: Bool = true,
        snoozedUntil: Date? = nil,
        lastCompletedAt: Date? = nil,
        completedTodayCount: Int = 0,
        completedDayKey: String? = nil
    ) {
        self.isEnabled = isEnabled
        self.intervalMinutes = max(1, min(720, intervalMinutes))
        self.activeStart = activeStart
        self.activeEnd = activeEnd
        self.sound = sound
        self.volume = max(0.0, min(1.0, volume))
        self.message = message
        self.respectQuietHours = respectQuietHours
        self.snoozedUntil = snoozedUntil
        self.lastCompletedAt = lastCompletedAt
        self.completedTodayCount = max(0, completedTodayCount)
        self.completedDayKey = completedDayKey
    }
}

public struct GeneralSettings: Codable, Equatable, Sendable {
    public var launchAtLogin: Bool
    public var globalNotificationsEnabled: Bool
    public var soundEnabled: Bool
    public var masterVolume: Double
    public var quietHours: QuietHours
    public var defaultSnoozeMinutes: Int
    public var defaultIntervalMinutes: Int
    public var appearanceMode: AppearanceMode

    public init(
        launchAtLogin: Bool = false,
        globalNotificationsEnabled: Bool = true,
        soundEnabled: Bool = true,
        masterVolume: Double = 0.8,
        quietHours: QuietHours = QuietHours(),
        defaultSnoozeMinutes: Int = 10,
        defaultIntervalMinutes: Int = 45,
        appearanceMode: AppearanceMode = .system
    ) {
        self.launchAtLogin = launchAtLogin
        self.globalNotificationsEnabled = globalNotificationsEnabled
        self.soundEnabled = soundEnabled
        self.masterVolume = max(0.0, min(1.0, masterVolume))
        self.quietHours = quietHours
        self.defaultSnoozeMinutes = max(1, min(60, defaultSnoozeMinutes))
        self.defaultIntervalMinutes = max(5, min(240, defaultIntervalMinutes))
        self.appearanceMode = appearanceMode
    }
}

public struct CareBellStoreData: Codable, Equatable, Sendable {
    public var schemaVersion: Int
    public var sleep: SleepReminderConfig
    public var alarms: [WakeUpAlarm]
    public var water: IntervalReminderConfig
    public var walking: IntervalReminderConfig
    public var breaks: IntervalReminderConfig
    public var general: GeneralSettings
    public var missedAlarms: [MissedAlarmRecord]
    public var lastActiveAt: Date?

    public init(
        schemaVersion: Int = 1,
        sleep: SleepReminderConfig = SleepReminderConfig(),
        alarms: [WakeUpAlarm] = [
            WakeUpAlarm(label: "Weekday Morning", isEnabled: true, time: TimeOfDay(hour: 7, minute: 0), repeatDays: Weekday.weekdays),
            WakeUpAlarm(label: "Weekend Gentle", isEnabled: false, time: TimeOfDay(hour: 8, minute: 30), repeatDays: Weekday.weekends, sound: .forestHarp)
        ],
        water: IntervalReminderConfig = IntervalReminderConfig(
            isEnabled: true,
            intervalMinutes: 60,
            activeStart: TimeOfDay(hour: 8, minute: 30),
            activeEnd: TimeOfDay(hour: 21, minute: 0),
            sound: .softBrook,
            volume: 0.7,
            message: "Have a glass of water and stay hydrated."
        ),
        walking: IntervalReminderConfig = IntervalReminderConfig(
            isEnabled: true,
            intervalMinutes: 90,
            activeStart: TimeOfDay(hour: 9, minute: 0),
            activeEnd: TimeOfDay(hour: 20, minute: 0),
            sound: .forestHarp,
            volume: 0.7,
            message: "Stand up, stretch your legs, and take a short walk."
        ),
        breaks: IntervalReminderConfig = IntervalReminderConfig(
            isEnabled: true,
            intervalMinutes: 30,
            activeStart: TimeOfDay(hour: 9, minute: 0),
            activeEnd: TimeOfDay(hour: 19, minute: 0),
            sound: .crispPulse,
            volume: 0.65,
            message: "Rest your eyes for 20 seconds — look at something 20 feet away."
        ),
        general: GeneralSettings = GeneralSettings(),
        missedAlarms: [MissedAlarmRecord] = [],
        lastActiveAt: Date? = nil
    ) {
        self.schemaVersion = schemaVersion
        self.sleep = sleep
        self.alarms = alarms
        self.water = water
        self.walking = walking
        self.breaks = breaks
        self.general = general
        self.missedAlarms = missedAlarms
        self.lastActiveAt = lastActiveAt
    }

    public mutating func sanitize() {
        sleep.volume = max(0.0, min(1.0, sleep.volume))
        if sleep.repeatDays.isEmpty {
            sleep.repeatDays = Weekday.allDays
        }
        for idx in alarms.indices {
            alarms[idx].volume = max(0.0, min(1.0, alarms[idx].volume))
            alarms[idx].snoozeMinutes = max(1, min(60, alarms[idx].snoozeMinutes))
        }
        water.intervalMinutes = max(1, min(720, water.intervalMinutes))
        water.volume = max(0.0, min(1.0, water.volume))
        walking.intervalMinutes = max(1, min(720, walking.intervalMinutes))
        walking.volume = max(0.0, min(1.0, walking.volume))
        breaks.intervalMinutes = max(1, min(720, breaks.intervalMinutes))
        breaks.volume = max(0.0, min(1.0, breaks.volume))
        general.masterVolume = max(0.0, min(1.0, general.masterVolume))
        general.defaultSnoozeMinutes = max(1, min(60, general.defaultSnoozeMinutes))
        general.defaultIntervalMinutes = max(5, min(240, general.defaultIntervalMinutes))
    }
}
