import Foundation
import UserNotifications

/// Local notifications for date-based reminders (WOF, rego, service by time).
/// Local notifications don't need push, so they work on a free Apple ID.
enum Reminders {
    static func refresh(wofExpiry: Date?, regoExpiry: Date?, nextServiceDate: Date?) async {
        let calendar = Calendar.current
        if let wof = wofExpiry, let warn = calendar.date(byAdding: .day, value: -14, to: wof) {
            await schedule(id: "wof", title: String(localized: "WOF runs out in 2 weeks"),
                           body: String(localized: "Your warrant of fitness expires on \(wof.formatted(date: .long, time: .omitted))."),
                           on: warn)
        } else {
            cancel("wof")
        }
        await refreshRego(expiry: regoExpiry)
        if let service = nextServiceDate {
            await schedule(id: "service", title: String(localized: "Van service due"),
                           body: String(localized: "It's been a while since the last service. Check the oil and book one in."),
                           on: service)
        } else {
            cancel("service")
        }
    }

    private static let regoExpiryKey = "regoReminderExpiry"
    private static let regoFireKey = "regoReminderFireDate"

    /// Unlike the others, rego falls back to the next morning when the 2-week mark
    /// has passed. The date picked is remembered per expiry, so that opening the Van
    /// tab again doesn't schedule a fresh reminder every day.
    private static func refreshRego(expiry: Date?) async {
        let defaults = UserDefaults.standard
        guard let expiry else {
            cancel("rego")
            defaults.removeObject(forKey: regoExpiryKey)
            defaults.removeObject(forKey: regoFireKey)
            return
        }
        let day = Calendar.current.startOfDay(for: expiry)
        let planned = defaults.object(forKey: regoExpiryKey) as? Date == day
            ? defaults.object(forKey: regoFireKey) as? Date : nil
        guard let fire = planned ?? regoReminderDate(expiry: expiry), fire > .now else {
            cancel("rego")
            return
        }
        let daysLeft = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: fire), to: day).day ?? 0
        let title = daysLeft == 14 ? String(localized: "Rego runs out in 2 weeks") : String(localized: "Rego runs out soon")
        let scheduled = await schedule(id: "rego", title: title,
                                       body: String(localized: "Your rego expires on \(expiry.formatted(date: .long, time: .omitted))."),
                                       on: fire)
        if scheduled {
            defaults.set(day, forKey: regoExpiryKey)
            defaults.set(fire, forKey: regoFireKey)
        }
    }

    /// 9 AM two weeks before the expiry or, if that has passed, the next 9 AM up to
    /// and including the expiry day. Nil once there is no such morning left.
    static func regoReminderDate(expiry: Date, now: Date = .now, calendar: Calendar = .current) -> Date? {
        let nine = DateComponents(hour: 9)
        let expiryDay = calendar.startOfDay(for: expiry)
        if let warnDay = calendar.date(byAdding: .day, value: -14, to: expiryDay),
           let warn = calendar.date(bySettingHour: 9, minute: 0, second: 0, of: warnDay), warn > now {
            return warn
        }
        guard let next = calendar.nextDate(after: now, matching: nine, matchingPolicy: .nextTime),
              calendar.startOfDay(for: next) <= expiryDay else { return nil }
        return next
    }

    @discardableResult
    private static func schedule(id: String, title: String, body: String, on date: Date) async -> Bool {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [id])
        guard date > .now else { return false }
        guard (try? await center.requestAuthorization(options: [.alert, .sound])) == true else { return false }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        var components = Calendar.current.dateComponents([.year, .month, .day], from: date)
        components.hour = 9
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        do {
            try await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
            return true
        } catch {
            return false
        }
    }

    private static func cancel(_ id: String) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [id])
    }
}
