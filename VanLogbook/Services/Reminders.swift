import Foundation
import UserNotifications

/// Local notifications for dates (WOF, rego, green warrant, service) and for
/// kilometres running out (road user charges, service).
/// Local notifications don't need push, so they work on a free Apple ID.
enum Reminders {
    static func refresh(wofExpiry: Date?, regoExpiry: Date?, selfContainedExpiry: Date?, nextServiceDate: Date?,
                        nextServiceKm: Int?, rucValidToKm: Int?, readings: [KmAlert.Reading]) async {
        await refreshExpiry(id: "wof", expiry: wofExpiry,
                            earlyTitle: String(localized: "WOF runs out in 2 weeks"),
                            soonTitle: String(localized: "WOF runs out soon")) {
            String(localized: "Your warrant of fitness expires on \($0).")
        }
        await refreshExpiry(id: "rego", expiry: regoExpiry,
                            earlyTitle: String(localized: "Rego runs out in 2 weeks"),
                            soonTitle: String(localized: "Rego runs out soon")) {
            String(localized: "Your rego expires on \($0).")
        }
        // Earlier than the others: an inspection can take a while to book.
        await refreshExpiry(id: "selfContainment", expiry: selfContainedExpiry, warnDays: 28,
                            earlyTitle: String(localized: "Green warrant runs out in 4 weeks"),
                            soonTitle: String(localized: "Green warrant runs out soon")) {
            String(localized: "Your self-containment warrant expires on \($0). Book an inspection to keep freedom camping.")
        }
        await refreshKm(id: "rucKm", target: rucValidToKm, readings: readings,
                        title: String(localized: "Road user charges running low")) { left, isEstimate in
            if isEstimate {
                String(localized: "At your usual pace, you have about \(KmAlert.warnKm.formatted()) km left. Check the odometer and buy more before they run out.")
            } else if left > 0 {
                String(localized: "You had \(left.formatted()) km left at your last odometer reading. Buy more before they run out.")
            } else {
                String(localized: "Your last odometer reading is past the end of your licence. Buy more before you drive on.")
            }
        }
        await refreshKm(id: "serviceKm", target: nextServiceKm, readings: readings,
                        title: String(localized: "Van service coming up")) { left, isEstimate in
            if isEstimate {
                String(localized: "At your usual pace, it's due in about \(KmAlert.warnKm.formatted()) km.")
            } else if left > 0 {
                String(localized: "It was due in \(left.formatted()) km at your last odometer reading.")
            } else {
                String(localized: "Your last odometer reading is past the service interval. Time to book one in.")
            }
        }
        if let service = nextServiceDate {
            await schedule(id: "service", title: String(localized: "Van service due"),
                           body: String(localized: "It's been a while since the last service. Check the oil and book one in."),
                           on: service)
        } else {
            cancel("service")
        }
    }

    /// Kilometre warnings. One plan per target and odometer reading, remembered so that
    /// opening the Van tab again doesn't repeat a warning that was already given.
    private static func refreshKm(id: String, target: Int?, readings: [KmAlert.Reading], title: String,
                                  body: (Int, Bool) -> String) async {
        let defaults = UserDefaults.standard
        let planKey = "\(id)ReminderPlan"
        let fireKey = "\(id)ReminderFireDate"
        guard let target, let alert = KmAlert.plan(targetKm: target, readings: readings) else {
            cancel(id)
            defaults.removeObject(forKey: planKey)
            defaults.removeObject(forKey: fireKey)
            return
        }
        let plan = "\(target)|\(alert.kmLeft)"
        if defaults.string(forKey: planKey) == plan, let planned = defaults.object(forKey: fireKey) as? Date,
           planned <= .now || !alert.isEstimate {
            // Already given, or already set for the next morning.
            return
        }
        if await schedule(id: id, title: title, body: body(alert.kmLeft, alert.isEstimate), on: alert.fireDate) {
            defaults.set(plan, forKey: planKey)
            defaults.set(alert.fireDate, forKey: fireKey)
        }
    }

    /// Expiry dates: some time before (two weeks by default), falling back to the next morning when that
    /// mark has passed. The date picked is remembered per expiry, so that
    /// opening the Van tab again doesn't schedule a fresh reminder every day.
    private static func refreshExpiry(id: String, expiry: Date?, warnDays: Int = 14, earlyTitle: String, soonTitle: String,
                                      body: (String) -> String) async {
        let defaults = UserDefaults.standard
        let expiryKey = "\(id)ReminderExpiry"
        let fireKey = "\(id)ReminderFireDate"
        guard let expiry else {
            cancel(id)
            defaults.removeObject(forKey: expiryKey)
            defaults.removeObject(forKey: fireKey)
            return
        }
        let day = Calendar.current.startOfDay(for: expiry)
        let planned = defaults.object(forKey: expiryKey) as? Date == day
            ? defaults.object(forKey: fireKey) as? Date : nil
        guard let fire = planned ?? expiryReminderDate(expiry: expiry, warnDays: warnDays), fire > .now else {
            cancel(id)
            return
        }
        let daysLeft = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: fire), to: day).day ?? 0
        let scheduled = await schedule(id: id, title: daysLeft == warnDays ? earlyTitle : soonTitle,
                                       body: body(expiry.formatted(date: .long, time: .omitted)), on: fire)
        if scheduled {
            defaults.set(day, forKey: expiryKey)
            defaults.set(fire, forKey: fireKey)
        }
    }

    /// 9 AM `warnDays` before the expiry or, if that has passed, the next 9 AM up to
    /// and including the expiry day. Nil once there is no such morning left.
    static func expiryReminderDate(expiry: Date, warnDays: Int = 14, now: Date = .now, calendar: Calendar = .current) -> Date? {
        let nine = DateComponents(hour: 9)
        let expiryDay = calendar.startOfDay(for: expiry)
        if let warnDay = calendar.date(byAdding: .day, value: -warnDays, to: expiryDay),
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
