import Foundation
@preconcurrency import UserNotifications

public enum NotificationPermissionState: String, Equatable, Sendable {
    case unknown
    case authorized
    case denied
    case provisional
    case unavailable

    public var displayLabel: String {
        switch self {
        case .unknown: return "Not Requested"
        case .authorized: return "Allowed"
        case .denied: return "Denied"
        case .provisional: return "Provisional"
        case .unavailable: return "Unavailable (Run .app bundle)"
        }
    }
}

public enum NotificationActionKind: String, Sendable {
    case snooze = "CAREBELL_ACTION_SNOOZE"
    case dismiss = "CAREBELL_ACTION_DISMISS"
    case markDone = "CAREBELL_ACTION_DONE"
}

public struct NotificationActionEvent: Sendable {
    public let reminderType: ReminderType
    public let alarmID: UUID?
    public let action: NotificationActionKind
}

@MainActor
public protocol NotificationScheduling: AnyObject {
    var permissionState: NotificationPermissionState { get }
    var onAction: (@MainActor (NotificationActionEvent) -> Void)? { get set }
    func configure()
    func requestAuthorization() async -> NotificationPermissionState
    func refreshAuthorizationStatus() async -> NotificationPermissionState
    func sync(occurrences: [ScheduledOccurrence], soundEnabled: Bool) async
    func sendTestNotification(type: ReminderType, title: String, body: String, sound: SoundChoice?, soundEnabled: Bool) async -> Bool
    func clearAllPending() async
}

@MainActor
public final class NotificationManager: NSObject, NotificationScheduling, UNUserNotificationCenterDelegate {
    public private(set) var permissionState: NotificationPermissionState = .unknown
    public var onAction: (@MainActor (NotificationActionEvent) -> Void)?

    private let maxPendingSlots = 48
    private var configured = false

    private var isBundledApp: Bool {
        Bundle.main.bundleIdentifier != nil && Bundle.main.bundlePath.hasSuffix(".app")
    }

    public override init() {
        super.init()
    }

    public func configure() {
        guard !configured else { return }
        configured = true
        guard isBundledApp else {
            permissionState = .unavailable
            return
        }

        let center = UNUserNotificationCenter.current()
        center.delegate = self

        let snoozeAction = UNNotificationAction(
            identifier: NotificationActionKind.snooze.rawValue,
            title: "Snooze",
            options: []
        )
        let dismissAction = UNNotificationAction(
            identifier: NotificationActionKind.dismiss.rawValue,
            title: "Dismiss",
            options: []
        )
        let doneAction = UNNotificationAction(
            identifier: NotificationActionKind.markDone.rawValue,
            title: "Mark Done",
            options: []
        )

        var categories = Set<UNNotificationCategory>()
        for type in ReminderType.allCases {
            let actions = type == .water ? [doneAction, snoozeAction] : [snoozeAction, dismissAction]
            categories.insert(
                UNNotificationCategory(
                    identifier: type.categoryIdentifier,
                    actions: actions,
                    intentIdentifiers: [],
                    options: []
                )
            )
        }
        center.setNotificationCategories(categories)
    }

    public func requestAuthorization() async -> NotificationPermissionState {
        configure()
        guard isBundledApp else {
            permissionState = .unavailable
            return .unavailable
        }
        let center = UNUserNotificationCenter.current()
        do {
            let granted = try await center.requestAuthorization(options: [.alert, .sound, .badge])
            permissionState = granted ? .authorized : await refreshAuthorizationStatus()
        } catch {
            permissionState = await refreshAuthorizationStatus()
        }
        return permissionState
    }

    public func refreshAuthorizationStatus() async -> NotificationPermissionState {
        guard isBundledApp else {
            permissionState = .unavailable
            return .unavailable
        }
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        switch settings.authorizationStatus {
        case .authorized:
            permissionState = .authorized
        case .denied:
            permissionState = .denied
        case .provisional:
            permissionState = .provisional
        case .notDetermined:
            permissionState = .unknown
        @unknown default:
            permissionState = .unknown
        }
        return permissionState
    }

    public func sync(occurrences: [ScheduledOccurrence], soundEnabled: Bool) async {
        configure()
        guard isBundledApp else { return }
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()

        let now = Date()
        var addedIdentifiers = Set<String>()
        let calendar = Calendar.current

        for occ in occurrences where occ.fireDate > now {
            guard addedIdentifiers.count < maxPendingSlots else { break }
            guard addedIdentifiers.insert(occ.id).inserted else { continue }

            let content = makeContent(
                type: occ.type,
                alarmID: occ.alarmID,
                title: occ.title,
                body: occ.message,
                sound: occ.sound,
                soundEnabled: soundEnabled
            )
            let comps = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: occ.fireDate)
            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
            let request = UNNotificationRequest(identifier: occ.id, content: content, trigger: trigger)
            try? await center.add(request)
        }
    }

    public func sendTestNotification(
        type: ReminderType,
        title: String,
        body: String,
        sound: SoundChoice?,
        soundEnabled: Bool
    ) async -> Bool {
        configure()
        guard isBundledApp else { return false }
        let status = await refreshAuthorizationStatus()
        if status == .unknown {
            _ = await requestAuthorization()
        }
        let content = makeContent(
            type: type,
            alarmID: nil,
            title: title,
            body: body,
            sound: sound,
            soundEnabled: soundEnabled
        )
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1.5, repeats: false)
        let request = UNNotificationRequest(
            identifier: "carebell.test.\(type.rawValue).\(Int(Date().timeIntervalSince1970))",
            content: content,
            trigger: trigger
        )
        do {
            try await UNUserNotificationCenter.current().add(request)
            return true
        } catch {
            return false
        }
    }

    public func clearAllPending() async {
        guard isBundledApp else { return }
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
    }

    private func makeContent(
        type: ReminderType,
        alarmID: UUID?,
        title: String,
        body: String,
        sound: SoundChoice?,
        soundEnabled: Bool
    ) -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.categoryIdentifier = type.categoryIdentifier
        var userInfo: [String: String] = ["reminderType": type.rawValue]
        if let alarmID {
            userInfo["alarmID"] = alarmID.uuidString
        }
        content.userInfo = userInfo

        if soundEnabled, let sound {
            if Bundle.main.url(forResource: sound.rawValue, withExtension: "wav") != nil
                || Bundle.main.url(forResource: sound.rawValue, withExtension: "wav", subdirectory: "Sounds") != nil {
                content.sound = UNNotificationSound(named: UNNotificationSoundName(sound.fileName))
            } else {
                content.sound = .default
            }
        } else {
            content.sound = nil
        }
        return content
    }

    public nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }

    public nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        let userInfo = response.notification.request.content.userInfo
        guard let typeRaw = userInfo["reminderType"] as? String,
              let type = ReminderType(rawValue: typeRaw) else {
            return
        }
        let alarmUUID = (userInfo["alarmID"] as? String).flatMap(UUID.init(uuidString:))
        let actionKind = NotificationActionKind(rawValue: response.actionIdentifier) ?? .dismiss

        await MainActor.run { [weak self] in
            self?.onAction?(
                NotificationActionEvent(
                    reminderType: type,
                    alarmID: alarmUUID,
                    action: actionKind
                )
            )
        }
    }
}
