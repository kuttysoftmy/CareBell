import Combine
import Foundation

@MainActor
public final class ReminderEngine: ObservableObject {
    @Published public var data: CareBellStoreData
    @Published public private(set) var currentTime: Date
    @Published public private(set) var nextOccurrence: ScheduledOccurrence?
    @Published public private(set) var todaySchedule: [ScheduledOccurrence] = []
    @Published public private(set) var allUpcoming: [ScheduledOccurrence] = []
    @Published public private(set) var ringingAlarm: WakeUpAlarm?
    @Published public private(set) var activeAlertOccurrence: ScheduledOccurrence?
    @Published public private(set) var notificationPermission: NotificationPermissionState = .unknown
    @Published public private(set) var launchAtLoginError: String?
    @Published public private(set) var statusBanner: String?

    private let store: StorePersisting
    private let scheduler: ScheduleManager
    public let soundManager: SoundPlaying
    public let notificationManager: NotificationScheduling
    private let launchManager: LaunchAtLoginManaging
    private var calendarProvider: @Sendable () -> Calendar
    private var dateProvider: @Sendable () -> Date

    private nonisolated(unsafe) var timer: Timer?
    private var lastDispatchedOccurrenceIDs = Set<String>()
    private nonisolated(unsafe) var observers: [NSObjectProtocol] = []

    public init(
        store: StorePersisting = PersistenceStore(),
        scheduler: ScheduleManager = ScheduleManager(),
        soundManager: SoundPlaying? = nil,
        notificationManager: NotificationScheduling? = nil,
        launchManager: LaunchAtLoginManaging? = nil,
        calendarProvider: @escaping @Sendable () -> Calendar = { Calendar.current },
        dateProvider: @escaping @Sendable () -> Date = { Date() },
        startTicker: Bool = true
    ) {
        self.store = store
        self.scheduler = scheduler
        self.soundManager = soundManager ?? SoundManager()
        self.notificationManager = notificationManager ?? NotificationManager()
        self.launchManager = launchManager ?? LaunchAtLoginManager()
        self.calendarProvider = calendarProvider
        self.dateProvider = dateProvider

        let now = dateProvider()
        self.currentTime = now
        var loaded = store.load()
        loaded.sanitize()

        let cal = calendarProvider()
        let todayKey = scheduler.dayKey(for: now, calendar: cal)
        if loaded.water.completedDayKey != todayKey {
            loaded.water.completedTodayCount = 0
            loaded.water.completedDayKey = todayKey
        }

        // Detect missed wake-up alarms since last active timestamp
        let newlyMissed = scheduler.detectMissedAlarms(
            alarms: loaded.alarms,
            lastActiveAt: loaded.lastActiveAt,
            now: now,
            calendar: cal
        )
        if !newlyMissed.isEmpty {
            let existingKeys = Set(loaded.missedAlarms.map { "\($0.alarmID.uuidString)-\(Int($0.scheduledTime.timeIntervalSince1970))" })
            for m in newlyMissed {
                let k = "\(m.alarmID.uuidString)-\(Int(m.scheduledTime.timeIntervalSince1970))"
                if !existingKeys.contains(k) {
                    loaded.missedAlarms.append(m)
                }
            }
        }
        loaded.lastActiveAt = now
        self.data = loaded
        try? store.save(loaded)

        self.notificationManager.onAction = { [weak self] event in
            self?.handleNotificationAction(event)
        }
        self.notificationManager.configure()
        self.notificationPermission = self.notificationManager.permissionState

        recalculateSchedules(syncSystemNotifications: true)

        if startTicker {
            installObservers()
            startTimer()
            Task { [weak self] in
                await self?.bootstrapPermissions()
            }
        }
    }

    deinit {
        timer?.invalidate()
        for obs in observers {
            NotificationCenter.default.removeObserver(obs)
        }
    }

    public var activeReminderCategoryCount: Int {
        var count = 0
        if data.sleep.isEnabled { count += 1 }
        if data.alarms.contains(where: \.isEnabled) { count += 1 }
        if data.water.isEnabled { count += 1 }
        if data.walking.isEnabled { count += 1 }
        if data.breaks.isEnabled { count += 1 }
        return count
    }

    public func bootstrapPermissions() async {
        let current = await notificationManager.refreshAuthorizationStatus()
        if current == .unknown {
            notificationPermission = await notificationManager.requestAuthorization()
        } else {
            notificationPermission = current
        }
        await notificationManager.sync(occurrences: allUpcoming, soundEnabled: data.general.soundEnabled)
    }

    public func requestNotificationPermission() async {
        notificationPermission = await notificationManager.requestAuthorization()
        await notificationManager.sync(occurrences: allUpcoming, soundEnabled: data.general.soundEnabled)
    }

    public func refreshNotificationPermission() async {
        notificationPermission = await notificationManager.refreshAuthorizationStatus()
    }

    public func commitChanges(syncNotifications: Bool = true) {
        data.sanitize()
        data.lastActiveAt = dateProvider()
        try? store.save(data)
        recalculateSchedules(syncSystemNotifications: syncNotifications)
    }

    public func recalculateSchedules(syncSystemNotifications: Bool = true) {
        let now = dateProvider()
        let cal = calendarProvider()
        currentTime = now

        let upcoming = scheduler.upcomingOccurrences(from: data, now: now, calendar: cal)
        allUpcoming = upcoming
        nextOccurrence = upcoming.first
        todaySchedule = scheduler.todaySchedule(from: data, now: now, calendar: cal)

        if syncSystemNotifications {
            let soundEnabled = data.general.soundEnabled
            Task { [weak self] in
                await self?.notificationManager.sync(occurrences: upcoming, soundEnabled: soundEnabled)
            }
        }
    }

    public func tick(now: Date? = nil) {
        let timestamp = now ?? dateProvider()
        let cal = calendarProvider()
        currentTime = timestamp

        let todayKey = scheduler.dayKey(for: timestamp, calendar: cal)
        if data.water.completedDayKey != todayKey {
            data.water.completedTodayCount = 0
            data.water.completedDayKey = todayKey
        }

        // Check Wake-up Alarms due in the current minute (or active snooze)
        let currentMinKey = scheduler.minuteKey(for: timestamp, calendar: cal)
        let currentTimeOfDay = TimeOfDay.from(date: timestamp, calendar: cal)
        let weekday = Weekday(rawValue: cal.component(.weekday, from: timestamp))

        for idx in data.alarms.indices where data.alarms[idx].isEnabled {
            let alarm = data.alarms[idx]
            var shouldRing = false

            if let snooze = alarm.snoozedUntil, snooze <= timestamp {
                shouldRing = true
                data.alarms[idx].snoozedUntil = nil
            } else if alarm.time == currentTimeOfDay,
                      alarm.lastFiredMinuteKey != currentMinKey,
                      (alarm.repeatDays.isEmpty || (weekday.map { alarm.repeatDays.contains($0) } ?? false)) {
                shouldRing = true
                data.alarms[idx].lastFiredMinuteKey = currentMinKey
            }

            if shouldRing {
                triggerRingingAlarm(data.alarms[idx])
                commitChanges(syncNotifications: true)
                return
            }
        }

        // Check if any interval / sleep occurrence just crossed `now` while app is running
        if data.general.globalNotificationsEnabled {
            for occ in allUpcoming where occ.type != .wakeup && occ.fireDate <= timestamp {
                if lastDispatchedOccurrenceIDs.insert(occ.id).inserted {
                    activeAlertOccurrence = occ
                    if data.general.soundEnabled {
                        soundManager.play(occ.sound, volume: occ.volume)
                    }
                    recalculateSchedules(syncSystemNotifications: true)
                    break
                }
            }
        }

        data.lastActiveAt = timestamp
        try? store.save(data)
    }

    private func triggerRingingAlarm(_ alarm: WakeUpAlarm) {
        ringingAlarm = alarm
        if data.general.soundEnabled {
            let vol = alarm.volume * data.general.masterVolume
            soundManager.playLoopingAlarm(alarm.sound, volume: vol)
        }
    }

    public func stopRingingAlarm() {
        soundManager.stop()
        if let active = ringingAlarm,
           let idx = data.alarms.firstIndex(where: { $0.id == active.id }) {
            data.alarms[idx].snoozedUntil = nil
        }
        ringingAlarm = nil
        commitChanges()
    }

    public func snoozeRingingAlarm() {
        guard let active = ringingAlarm else { return }
        soundManager.stop()
        if let idx = data.alarms.firstIndex(where: { $0.id == active.id }) {
            data.alarms[idx].snoozedUntil = scheduler.snoozeDate(from: dateProvider(), minutes: active.snoozeMinutes)
        }
        ringingAlarm = nil
        statusBanner = "Snoozed \(active.label) for \(active.snoozeMinutes) min."
        commitChanges()
    }

    public func snooze(type: ReminderType, alarmID: UUID? = nil, minutes: Int? = nil) {
        let now = dateProvider()
        let mins = max(1, minutes ?? data.general.defaultSnoozeMinutes)
        let target = scheduler.snoozeDate(from: now, minutes: mins)

        switch type {
        case .sleep:
            data.sleep.snoozedUntil = target
        case .wakeup:
            if let alarmID, let idx = data.alarms.firstIndex(where: { $0.id == alarmID }) {
                let dur = minutes ?? data.alarms[idx].snoozeMinutes
                data.alarms[idx].snoozedUntil = scheduler.snoozeDate(from: now, minutes: dur)
            } else if let idx = data.alarms.indices.first(where: { data.alarms[$0].isEnabled }) {
                let dur = minutes ?? data.alarms[idx].snoozeMinutes
                data.alarms[idx].snoozedUntil = scheduler.snoozeDate(from: now, minutes: dur)
            }
        case .water:
            data.water.snoozedUntil = target
        case .walking:
            data.walking.snoozedUntil = target
        case .breaks:
            data.breaks.snoozedUntil = target
        }

        if activeAlertOccurrence?.type == type {
            activeAlertOccurrence = nil
        }
        soundManager.stop()
        statusBanner = "Snoozed \(type.displayName) reminder for \(mins) min."
        commitChanges()
    }

    public func dismiss(type: ReminderType, alarmID: UUID? = nil) {
        switch type {
        case .sleep:
            data.sleep.snoozedUntil = nil
        case .wakeup:
            if let alarmID, let idx = data.alarms.firstIndex(where: { $0.id == alarmID }) {
                data.alarms[idx].snoozedUntil = nil
            }
            if ringingAlarm?.id == alarmID || alarmID == nil {
                ringingAlarm = nil
            }
        case .water:
            data.water.snoozedUntil = nil
            data.water.lastCompletedAt = dateProvider()
        case .walking:
            data.walking.snoozedUntil = nil
            data.walking.lastCompletedAt = dateProvider()
        case .breaks:
            data.breaks.snoozedUntil = nil
            data.breaks.lastCompletedAt = dateProvider()
        }

        if activeAlertOccurrence?.type == type {
            activeAlertOccurrence = nil
        }
        soundManager.stop()
        commitChanges()
    }

    public func markWaterDone() {
        let now = dateProvider()
        let todayKey = scheduler.dayKey(for: now, calendar: calendarProvider())
        if data.water.completedDayKey != todayKey {
            data.water.completedTodayCount = 0
            data.water.completedDayKey = todayKey
        }
        data.water.completedTodayCount += 1
        data.water.lastCompletedAt = now
        data.water.snoozedUntil = nil
        if activeAlertOccurrence?.type == .water {
            activeAlertOccurrence = nil
        }
        soundManager.stop()
        statusBanner = "Logged glass #\(data.water.completedTodayCount) today."
        commitChanges()
    }

    public func addWakeUpAlarm() {
        let newAlarm = WakeUpAlarm(
            label: "Alarm \(data.alarms.count + 1)",
            isEnabled: true,
            time: TimeOfDay(hour: 7, minute: 30),
            repeatDays: Weekday.allDays,
            sound: .morningBell,
            volume: 0.85,
            snoozeMinutes: data.general.defaultSnoozeMinutes
        )
        data.alarms.append(newAlarm)
        commitChanges()
    }

    public func deleteWakeUpAlarm(id: UUID) {
        if ringingAlarm?.id == id {
            stopRingingAlarm()
        }
        data.alarms.removeAll { $0.id == id }
        commitChanges()
    }

    public func dismissMissedAlarms() {
        data.missedAlarms.removeAll()
        commitChanges(syncNotifications: false)
    }

    public func setLaunchAtLogin(_ enabled: Bool) {
        switch launchManager.setEnabled(enabled) {
        case .success(let actual):
            data.general.launchAtLogin = actual
            launchAtLoginError = nil
        case .failure(let err):
            data.general.launchAtLogin = false
            launchAtLoginError = err.localizedDescription
        }
        commitChanges(syncNotifications: false)
    }

    public func previewSound(_ sound: SoundChoice, volume: Double? = nil) {
        let effective = (volume ?? 1.0) * data.general.masterVolume
        soundManager.play(sound, volume: effective)
    }

    public func triggerTestWakeUpAlarmPreview(_ alarm: WakeUpAlarm) {
        triggerRingingAlarm(alarm)
    }

    public func sendTestNotification(for type: ReminderType) async {
        let sound: SoundChoice
        let title: String
        let body: String
        switch type {
        case .sleep:
            sound = data.sleep.sound
            title = "Bedtime Reminder"
            body = data.sleep.message
        case .wakeup:
            sound = data.alarms.first?.sound ?? .morningBell
            title = "Wake-up Alarm"
            body = "Good morning! Time to wake up."
        case .water:
            sound = data.water.sound
            title = "Hydration Reminder"
            body = data.water.message
        case .walking:
            sound = data.walking.sound
            title = "Walking Reminder"
            body = data.walking.message
        case .breaks:
            sound = data.breaks.sound
            title = "Screen Break Reminder"
            body = data.breaks.message
        }

        if data.general.soundEnabled {
            soundManager.play(sound, volume: data.general.masterVolume)
        }
        let sent = await notificationManager.sendTestNotification(
            type: type,
            title: title,
            body: body,
            sound: sound,
            soundEnabled: data.general.soundEnabled
        )
        statusBanner = sent
            ? "Test \(type.displayName) notification scheduled (arrives in ~1.5s)."
            : "Played sound locally (system notification banner requires signed CareBell.app permission)."
    }

    public func resetToDefaults() {
        soundManager.stop()
        ringingAlarm = nil
        activeAlertOccurrence = nil
        if let fresh = try? store.reset() {
            data = fresh
        } else {
            data = CareBellStoreData()
        }
        launchAtLoginError = nil
        statusBanner = "All settings restored to defaults."
        recalculateSchedules(syncSystemNotifications: true)
    }

    public func handleNotificationAction(_ event: NotificationActionEvent) {
        switch event.action {
        case .snooze:
            snooze(type: event.reminderType, alarmID: event.alarmID)
        case .markDone:
            if event.reminderType == .water {
                markWaterDone()
            } else {
                dismiss(type: event.reminderType, alarmID: event.alarmID)
            }
        case .dismiss:
            dismiss(type: event.reminderType, alarmID: event.alarmID)
        }
    }

    private func installObservers() {
        let tzObs = NotificationCenter.default.addObserver(
            forName: NSNotification.Name.NSSystemTimeZoneDidChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.recalculateSchedules(syncSystemNotifications: true)
            }
        }
        let dayObs = NotificationCenter.default.addObserver(
            forName: NSNotification.Name.NSCalendarDayChanged,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.recalculateSchedules(syncSystemNotifications: true)
            }
        }
        observers = [tzObs, dayObs]
    }

    private func startTimer() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 5.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.tick()
            }
        }
    }
}
