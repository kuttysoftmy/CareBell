import Foundation

public struct ScheduleManager: Sendable {
    public init() {}

    public func dayKey(for date: Date, calendar: Calendar) -> String {
        let comps = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", comps.year ?? 0, comps.month ?? 0, comps.day ?? 0)
    }

    public func minuteKey(for date: Date, calendar: Calendar) -> String {
        let comps = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        return String(
            format: "%04d-%02d-%02d-%02d:%02d",
            comps.year ?? 0,
            comps.month ?? 0,
            comps.day ?? 0,
            comps.hour ?? 0,
            comps.minute ?? 0
        )
    }

    public func snoozeDate(from now: Date, minutes: Int) -> Date {
        let clamped = max(1, min(120, minutes))
        return now.addingTimeInterval(TimeInterval(clamped * 60))
    }

    /// Computes next scheduled date for a daily/weekday time-of-day reminder.
    /// If `repeatDays` is empty, treats it as everyday (single-shot / daily fallback).
    public func nextTimeOfDayOccurrence(
        time: TimeOfDay,
        repeatDays: Set<Weekday>,
        snoozedUntil: Date?,
        after now: Date,
        calendar: Calendar
    ) -> (date: Date, isSnoozed: Bool)? {
        if let snooze = snoozedUntil, snooze > now {
            return (snooze, true)
        }

        let validDays = repeatDays.isEmpty ? Weekday.allDays : repeatDays
        let startOfToday = calendar.startOfDay(for: now)

        for dayOffset in 0...8 {
            guard let candidateDay = calendar.date(byAdding: .day, value: dayOffset, to: startOfToday) else {
                continue
            }
            let wdValue = calendar.component(.weekday, from: candidateDay)
            guard let weekday = Weekday(rawValue: wdValue), validDays.contains(weekday) else {
                continue
            }
            let candidate = time.toDate(on: candidateDay, calendar: calendar)
            if candidate > now {
                return (candidate, false)
            }
        }
        return nil
    }

    /// Checks whether `date` falls within [activeStart, activeEnd].
    public func isWithinActiveWindow(date: Date, start: TimeOfDay, end: TimeOfDay, calendar: Calendar) -> Bool {
        let t = TimeOfDay.from(date: date, calendar: calendar).totalMinutes
        let s = start.totalMinutes
        let e = end.totalMinutes
        if s == e { return true }
        if s < e {
            return t >= s && t <= e
        } else {
            return t >= s || t <= e
        }
    }

    /// Computes the next valid fire date for an interval-based reminder (Water, Walking, Breaks),
    /// respecting active hours and Quiet Hours across day boundaries and DST transitions.
    public func nextIntervalOccurrence(
        config: IntervalReminderConfig,
        quietHours: QuietHours,
        after now: Date,
        calendar: Calendar
    ) -> (date: Date, isSnoozed: Bool)? {
        guard config.isEnabled else { return nil }
        let safeInterval = max(1, min(720, config.intervalMinutes))

        if let snooze = config.snoozedUntil, snooze > now {
            if !config.respectQuietHours || !quietHours.contains(date: snooze, calendar: calendar) {
                return (snooze, true)
            }
        }

        // Anchor from lastCompletedAt if recent; otherwise start at `now + interval` aligned cleanly.
        var candidate: Date
        if let lastDone = config.lastCompletedAt, lastDone <= now {
            let elapsed = now.timeIntervalSince(lastDone)
            let intervalSec = TimeInterval(safeInterval * 60)
            let steps = floor(elapsed / intervalSec) + 1
            candidate = lastDone.addingTimeInterval(steps * intervalSec)
        } else {
            candidate = now.addingTimeInterval(TimeInterval(safeInterval * 60))
        }

        // Advance forward up to 48 hours in small increments until within active window & outside quiet hours
        let maxSearchEnd = now.addingTimeInterval(48 * 3600)
        var iterations = 0
        while candidate <= maxSearchEnd && iterations < 3000 {
            iterations += 1
            let inActive = isWithinActiveWindow(date: candidate, start: config.activeStart, end: config.activeEnd, calendar: calendar)
            let inQuiet = config.respectQuietHours && quietHours.contains(date: candidate, calendar: calendar)
            if inActive && !inQuiet && candidate > now {
                return (candidate, false)
            }
            if !inActive {
                // Jump cleanly to next activeStart if before activeStart today/tomorrow
                let todayStart = config.activeStart.toDate(on: candidate, calendar: calendar)
                if todayStart > candidate {
                    candidate = todayStart
                } else if let tomorrow = calendar.date(byAdding: .day, value: 1, to: candidate) {
                    candidate = config.activeStart.toDate(on: tomorrow, calendar: calendar)
                } else {
                    candidate = candidate.addingTimeInterval(TimeInterval(safeInterval * 60))
                }
            } else {
                // In quiet hours: step by interval (or 15 min) until out of quiet hours
                candidate = candidate.addingTimeInterval(TimeInterval(min(safeInterval, 15) * 60))
            }
        }
        return nil
    }

    public func upcomingOccurrences(
        from data: CareBellStoreData,
        now: Date,
        calendar: Calendar,
        limitPerIntervalType: Int = 8
    ) -> [ScheduledOccurrence] {
        guard data.general.globalNotificationsEnabled else { return [] }

        var results: [ScheduledOccurrence] = []

        if data.sleep.isEnabled,
           let nextSleep = nextTimeOfDayOccurrence(
               time: data.sleep.bedtime,
               repeatDays: data.sleep.repeatDays,
               snoozedUntil: data.sleep.snoozedUntil,
               after: now,
               calendar: calendar
           ) {
            results.append(
                ScheduledOccurrence(
                    id: "carebell.sleep.\(minuteKey(for: nextSleep.date, calendar: calendar))",
                    type: .sleep,
                    title: "Bedtime Reminder",
                    message: data.sleep.message,
                    fireDate: nextSleep.date,
                    sound: data.sleep.sound,
                    volume: data.sleep.volume * data.general.masterVolume,
                    isSnoozed: nextSleep.isSnoozed
                )
            )
        }

        for alarm in data.alarms where alarm.isEnabled {
            if let nextAlarm = nextTimeOfDayOccurrence(
                time: alarm.time,
                repeatDays: alarm.repeatDays,
                snoozedUntil: alarm.snoozedUntil,
                after: now,
                calendar: calendar
            ) {
                results.append(
                    ScheduledOccurrence(
                        id: "carebell.wakeup.\(alarm.id.uuidString).\(minuteKey(for: nextAlarm.date, calendar: calendar))",
                        type: .wakeup,
                        alarmID: alarm.id,
                        title: alarm.label.isEmpty ? "Wake-up Alarm" : alarm.label,
                        message: "Good morning! Time to wake up.",
                        fireDate: nextAlarm.date,
                        sound: alarm.sound,
                        volume: alarm.volume * data.general.masterVolume,
                        isSnoozed: nextAlarm.isSnoozed
                    )
                )
            }
        }

        let intervalEntries: [(ReminderType, String, IntervalReminderConfig)] = [
            (.water, "Hydration Reminder", data.water),
            (.walking, "Walking Reminder", data.walking),
            (.breaks, "Screen Break Reminder", data.breaks)
        ]

        for (type, title, config) in intervalEntries where config.isEnabled {
            var cursor = now
            var localConfig = config
            var count = 0
            while count < limitPerIntervalType {
                guard let occ = nextIntervalOccurrence(
                    config: localConfig,
                    quietHours: data.general.quietHours,
                    after: cursor,
                    calendar: calendar
                ) else { break }

                results.append(
                    ScheduledOccurrence(
                        id: "carebell.\(type.rawValue).\(minuteKey(for: occ.date, calendar: calendar))",
                        type: type,
                        title: title,
                        message: config.message,
                        fireDate: occ.date,
                        sound: config.sound,
                        volume: config.volume * data.general.masterVolume,
                        isSnoozed: occ.isSnoozed
                    )
                )
                count += 1
                localConfig.snoozedUntil = nil
                localConfig.lastCompletedAt = occ.date
                cursor = occ.date
            }
        }

        // Deduplicate strictly by identifier and sort chronologically
        var seen = Set<String>()
        var deduped: [ScheduledOccurrence] = []
        for item in results.sorted(by: { $0.fireDate < $1.fireDate }) {
            if seen.insert(item.id).inserted {
                deduped.append(item)
            }
        }
        return deduped
    }

    public func todaySchedule(from data: CareBellStoreData, now: Date, calendar: Calendar) -> [ScheduledOccurrence] {
        let all = upcomingOccurrences(from: data, now: now, calendar: calendar, limitPerIntervalType: 16)
        let today = dayKey(for: now, calendar: calendar)
        return all.filter { dayKey(for: $0.fireDate, calendar: calendar) == today }
    }

    /// Detects alarms that were scheduled between `lastActiveAt` and `now` (while app was closed or Mac slept)
    /// and were not already marked fired.
    public func detectMissedAlarms(
        alarms: [WakeUpAlarm],
        lastActiveAt: Date?,
        now: Date,
        calendar: Calendar
    ) -> [MissedAlarmRecord] {
        guard let lastActive = lastActiveAt, lastActive < now else { return [] }
        // Only check up to last 48 hours to avoid spamming stale missed alarms
        let windowStart = max(lastActive, now.addingTimeInterval(-48 * 3600))
        var missed: [MissedAlarmRecord] = []

        for alarm in alarms where alarm.isEnabled {
            let validDays = alarm.repeatDays.isEmpty ? Weekday.allDays : alarm.repeatDays
            let startDay = calendar.startOfDay(for: windowStart)
            for offset in 0...2 {
                guard let day = calendar.date(byAdding: .day, value: offset, to: startDay) else { continue }
                let wdVal = calendar.component(.weekday, from: day)
                guard let wd = Weekday(rawValue: wdVal), validDays.contains(wd) else { continue }
                let scheduled = alarm.time.toDate(on: day, calendar: calendar)
                // Give a 60s grace margin before considering missed
                if scheduled > windowStart && scheduled < now.addingTimeInterval(-60) {
                    let key = minuteKey(for: scheduled, calendar: calendar)
                    if alarm.lastFiredMinuteKey != key {
                        missed.append(
                            MissedAlarmRecord(
                                alarmID: alarm.id,
                                label: alarm.label.isEmpty ? "Wake-up Alarm" : alarm.label,
                                scheduledTime: scheduled,
                                detectedAt: now
                            )
                        )
                    }
                }
            }
        }
        return missed.sorted(by: { $0.scheduledTime < $1.scheduledTime })
    }
}
