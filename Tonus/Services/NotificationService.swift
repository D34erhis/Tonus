import Foundation
import TonusCore
import UserNotifications

/// Lokale Mitteilungen: Ende der Satzpause und Erinnerung an Trainingstage.
enum NotificationService {
    private static let restID = "tonus.rest"
    private static let reminderPrefix = "tonus.reminder."

    static func requestPermission() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
    }

    /// Noch nie gefragt: Dann erklärt die App erst den Zweck, bevor iOS fragt.
    static func wasNeverAsked() async -> Bool {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus == .notDetermined
    }

    static func isDenied() async -> Bool {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus == .denied
    }

    static func scheduleRest(end: Date, next: String, sound: Bool) {
        cancelRest()
        let seconds = end.timeIntervalSinceNow
        guard seconds > 1 else { return }
        let content = UNMutableNotificationContent()
        content.title = String(localized: "Pause vorbei")
        content.body = next
        content.interruptionLevel = .timeSensitive
        if sound { content.sound = .default }
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: restID, content: content, trigger: UNTimeIntervalNotificationTrigger(timeInterval: seconds, repeats: false)))
    }

    static func cancelRest() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [restID])
        UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: [restID])
    }

    /// Wöchentliche Erinnerungen an allen Trainingstagen des Plans.
    static func updateReminders(minute: Int?, weekdays: [Int]) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: (1 ... 7).map { reminderPrefix + "\($0)" })
        guard let minute else { return }
        for day in weekdays {
            let content = UNMutableNotificationContent()
            content.title = String(localized: "Heute ist Trainingstag")
            content.body = String(localized: "Deine nächste Einheit steht bereit.")
            content.sound = .default
            var date = DateComponents()
            date.weekday = day % 7 + 1 // Apple zählt ab Sonntag = 1
            date.hour = minute / 60
            date.minute = minute % 60
            center.add(UNNotificationRequest(identifier: reminderPrefix + "\(day)", content: content, trigger: UNCalendarNotificationTrigger(dateMatching: date, repeats: true)))
        }
    }

    static func removeAll() {
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
        UNUserNotificationCenter.current().removeAllDeliveredNotifications()
    }
}
