import Foundation
import UserNotifications

/// Local notifications for date-based reminders (WOF, service by time).
/// Local notifications don't need push, so they work on a free Apple ID.
enum Reminders {
    static func refresh(wofExpiry: Date?, nextServiceDate: Date?) async {
        let calendar = Calendar.current
        if let wof = wofExpiry, let warn = calendar.date(byAdding: .day, value: -14, to: wof) {
            await schedule(id: "wof", title: "WOF runs out in 2 weeks",
                           body: "Your warrant of fitness expires on \(wof.formatted(date: .long, time: .omitted)).",
                           on: warn)
        } else {
            cancel("wof")
        }
        if let service = nextServiceDate {
            await schedule(id: "service", title: "Van service due",
                           body: "It's been a while since the last service. Check the oil and book one in.",
                           on: service)
        } else {
            cancel("service")
        }
    }

    private static func schedule(id: String, title: String, body: String, on date: Date) async {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [id])
        guard date > .now else { return }
        guard (try? await center.requestAuthorization(options: [.alert, .sound])) == true else { return }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        var components = Calendar.current.dateComponents([.year, .month, .day], from: date)
        components.hour = 9
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        try? await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }

    private static func cancel(_ id: String) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [id])
    }
}
