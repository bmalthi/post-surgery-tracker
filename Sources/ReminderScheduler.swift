import Foundation
import UserNotifications

@MainActor
final class ReminderScheduler: ObservableObject {
    @Published var authorizationStatus: UNAuthorizationStatus = .notDetermined

    private let center = UNUserNotificationCenter.current()
    private let primaryIdentifier = "com.bmalthi.postsurgerytracker.syncReminder"
    private let cliffGuardIdentifier = "com.bmalthi.postsurgerytracker.cliffGuard"

    init() {
        Task { await refreshAuthorizationStatus() }
    }

    func refreshAuthorizationStatus() async {
        let settings = await center.notificationSettings()
        authorizationStatus = settings.authorizationStatus
    }

    func applySchedule(for settings: RecoverySettings) async {
        center.removePendingNotificationRequests(withIdentifiers: [primaryIdentifier, cliffGuardIdentifier])

        guard let intervalDays = settings.cadence.intervalDays else {
            await refreshAuthorizationStatus()
            return
        }

        let granted: Bool
        do {
            granted = try await center.requestAuthorization(options: [.alert, .sound, .badge])
        } catch {
            granted = false
        }
        await refreshAuthorizationStatus()
        guard granted else { return }

        let content = UNMutableNotificationContent()
        content.title = "Recovery Check-In Ready"
        content.body = "Open PostSurgery to pull your latest Apple Health gait, volume, and physiology metrics into your local buffer."
        content.sound = .default

        let trigger: UNNotificationTrigger
        if intervalDays == 7 {
            var comps = DateComponents()
            comps.weekday = settings.reminderWeekday
            comps.hour = settings.reminderHour
            comps.minute = 0
            trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: true)
        } else {
            // Gap-safe repeating cadence (3, 5, or 6 days)
            let seconds = TimeInterval(intervalDays * 86_400)
            trigger = UNTimeIntervalNotificationTrigger(timeInterval: seconds, repeats: true)
        }

        let req = UNNotificationRequest(identifier: primaryIdentifier, content: content, trigger: trigger)
        try? await center.add(req)

        // Day-5.8 one-shot cliff guard for <=6d cadences; reset forward on every sync/schedule update
        if intervalDays <= 6 {
            let guardContent = UNMutableNotificationContent()
            guardContent.title = "Motion Buffer Overwrites Tomorrow"
            guardContent.body = "You missed an earlier check-in — open PostSurgery today so your 7-day motion window stays gap-free."
            guardContent.sound = .default
            let guardTrigger = UNTimeIntervalNotificationTrigger(timeInterval: 5.8 * 86_400, repeats: false)
            let guardReq = UNNotificationRequest(identifier: cliffGuardIdentifier, content: guardContent, trigger: guardTrigger)
            try? await center.add(guardReq)
        }
    }
}
