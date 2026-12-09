import Foundation

public enum ReminderType: String, Codable, CaseIterable, Identifiable, Sendable {
    case sleep
    case wakeup
    case water
    case walking
    case breaks

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .sleep: return "Sleep"
        case .wakeup: return "Wake-up"
        case .water: return "Water"
        case .walking: return "Walking"
        case .breaks: return "Breaks"
        }
    }

    public var systemImage: String {
        switch self {
        case .sleep: return "moon.stars.fill"
        case .wakeup: return "sunrise.fill"
        case .water: return "drop.fill"
        case .walking: return "figure.walk"
        case .breaks: return "eye.fill"
        }
    }

    public var categoryIdentifier: String {
        "CAREBELL_CATEGORY_\(rawValue.uppercased())"
    }
}

public enum Weekday: Int, Codable, CaseIterable, Identifiable, Comparable, Sendable {
    case sunday = 1
    case monday = 2
    case tuesday = 3
    case wednesday = 4
    case thursday = 5
    case friday = 6
    case saturday = 7

    public var id: Int { rawValue }

    public static func < (lhs: Weekday, rhs: Weekday) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    public var shortName: String {
        switch self {
        case .sunday: return "Sun"
        case .monday: return "Mon"
        case .tuesday: return "Tue"
        case .wednesday: return "Wed"
        case .thursday: return "Thu"
        case .friday: return "Fri"
        case .saturday: return "Sat"
        }
    }

    public var tinyLabel: String {
        switch self {
        case .sunday: return "S"
        case .monday: return "M"
        case .tuesday: return "T"
        case .wednesday: return "W"
        case .thursday: return "T"
        case .friday: return "F"
        case .saturday: return "S"
        }
    }

    public static let allDays: Set<Weekday> = Set(Weekday.allCases)
    public static let weekdays: Set<Weekday> = [.monday, .tuesday, .wednesday, .thursday, .friday]
    public static let weekends: Set<Weekday> = [.saturday, .sunday]
}

public struct TimeOfDay: Codable, Equatable, Hashable, Comparable, Sendable {
    public var hour: Int
    public var minute: Int

    public init(hour: Int, minute: Int) {
        self.hour = max(0, min(23, hour))
        self.minute = max(0, min(59, minute))
    }

    public var totalMinutes: Int { hour * 60 + minute }

    public static func < (lhs: TimeOfDay, rhs: TimeOfDay) -> Bool {
        lhs.totalMinutes < rhs.totalMinutes
    }

    public func toDate(on referenceDay: Date, calendar: Calendar) -> Date {
        var comps = calendar.dateComponents([.year, .month, .day], from: referenceDay)
        comps.hour = hour
        comps.minute = minute
        comps.second = 0
        return calendar.date(from: comps) ?? referenceDay
    }

    public static func from(date: Date, calendar: Calendar = .current) -> TimeOfDay {
        let comps = calendar.dateComponents([.hour, .minute], from: date)
        return TimeOfDay(hour: comps.hour ?? 0, minute: comps.minute ?? 0)
    }

    public var formattedString: String {
        let h12 = hour % 12 == 0 ? 12 : hour % 12
        let ampm = hour < 12 ? "AM" : "PM"
        return String(format: "%d:%02d %@", h12, minute, ampm)
    }
}

public struct QuietHours: Codable, Equatable, Sendable {
    public var isEnabled: Bool
    public var start: TimeOfDay
    public var end: TimeOfDay

    public init(isEnabled: Bool = true, start: TimeOfDay = TimeOfDay(hour: 22, minute: 30), end: TimeOfDay = TimeOfDay(hour: 7, minute: 0)) {
        self.isEnabled = isEnabled
        self.start = start
        self.end = end
    }

    public func contains(date: Date, calendar: Calendar) -> Bool {
        guard isEnabled else { return false }
        let t = TimeOfDay.from(date: date, calendar: calendar).totalMinutes
        let s = start.totalMinutes
        let e = end.totalMinutes
        if s == e { return false }
        if s < e {
            return t >= s && t < e
        } else {
            // Spans midnight (e.g. 22:30 -> 07:00)
            return t >= s || t < e
        }
    }
}

public enum SoundChoice: String, Codable, CaseIterable, Identifiable, Sendable {
    case gentleChime = "gentle_chime"
    case morningBell = "morning_bell"
    case softBrook = "soft_brook"
    case forestHarp = "forest_harp"
    case crispPulse = "crisp_pulse"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .gentleChime: return "Gentle Chime"
        case .morningBell: return "Morning Bell"
        case .softBrook: return "Soft Brook"
        case .forestHarp: return "Forest Harp"
        case .crispPulse: return "Crisp Pulse"
        }
    }

    public var description: String {
        switch self {
        case .gentleChime: return "Warm harmonic chime suited for wind-down and breaks."
        case .morningBell: return "Uplifting resonant bell cadence for wake-up alarms."
        case .softBrook: return "Light airy water-drop arpeggio for hydration reminders."
        case .forestHarp: return "Plucked pentatonic tone encouraging mindful movement."
        case .crispPulse: return "Minimalist two-note Zen bowl tap for posture & eye breaks."
        }
    }

    public var fileName: String { "\(rawValue).wav" }
}

public enum AppearanceMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case system
    case light
    case dark

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .system: return "System"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }
}

public struct ScheduledOccurrence: Identifiable, Equatable, Sendable {
    public let id: String
    public let type: ReminderType
    public let alarmID: UUID?
    public let title: String
    public let message: String
    public let fireDate: Date
    public let sound: SoundChoice
    public let volume: Double
    public let isSnoozed: Bool

    public init(
        id: String,
        type: ReminderType,
        alarmID: UUID? = nil,
        title: String,
        message: String,
        fireDate: Date,
        sound: SoundChoice,
        volume: Double,
        isSnoozed: Bool = false
    ) {
        self.id = id
        self.type = type
        self.alarmID = alarmID
        self.title = title
        self.message = message
        self.fireDate = fireDate
        self.sound = sound
        self.volume = max(0.0, min(1.0, volume))
        self.isSnoozed = isSnoozed
    }
}

public struct MissedAlarmRecord: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public let alarmID: UUID
    public let label: String
    public let scheduledTime: Date
    public let detectedAt: Date

    public init(id: UUID = UUID(), alarmID: UUID, label: String, scheduledTime: Date, detectedAt: Date) {
        self.id = id
        self.alarmID = alarmID
        self.label = label
        self.scheduledTime = scheduledTime
        self.detectedAt = detectedAt
    }
}
