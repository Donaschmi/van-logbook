import Foundation
import SwiftData
import UserNotifications

/// A local notification each evening asking you to log tonight's spot, skipped
/// on nights already logged. Local notifications can't check the logbook when
/// they fire, so we schedule the next two weeks one by one and re-plan them
/// whenever the logbook changes or the app opens. If the app isn't opened for
/// two weeks, the reminders stop until it is.
enum EveningReminder {
    static let enabledKey = "eveningReminderOn"
    static let minutesKey = "eveningReminderMinutes"
    static let defaultMinutes = 20 * 60
    private static let daysAhead = 14
    private static let idPrefix = "evening-"

    static var isEnabled: Bool { UserDefaults.standard.bool(forKey: enabledKey) }

    static var minutesAfterMidnight: Int {
        UserDefaults.standard.object(forKey: minutesKey) as? Int ?? defaultMinutes
    }

    /// Asks for permission. Returns false if the user said no.
    static func requestPermission() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
    }

    @MainActor
    static func reschedule(container: ModelContainer) async {
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests()
        center.removePendingNotificationRequests(withIdentifiers: pending.map(\.identifier).filter { $0.hasPrefix(idPrefix) })

        guard isEnabled else { return }
        let settings = await center.notificationSettings()
        guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else { return }

        let stays = (try? ModelContext(container).fetch(FetchDescriptor<Stay>())) ?? []
        let logged = Set(stays.map(\.day))
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        let minutes = minutesAfterMidnight

        for offset in 0..<daysAhead {
            guard let day = calendar.date(byAdding: .day, value: offset, to: today),
                  !logged.contains(day),
                  let fire = calendar.date(byAdding: .minute, value: minutes, to: day),
                  fire > .now
            else { continue }

            let content = UNMutableNotificationContent()
            content.title = String(localized: "Where are you sleeping tonight?")
            content.body = String(localized: "Log tonight's spot while you're there. GPS works without signal.")
            content.sound = .default
            let components = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            let id = idPrefix + day.formatted(.iso8601.year().month().day())
            try? await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
        }
    }
}
