import Foundation

/// When to warn that a number of kilometres is nearly used up (road user charges,
/// service). The app can't see the van move, so between two odometer readings it
/// estimates from how far the van has been going per day.
struct KmAlert: Equatable {
    struct Reading {
        let date: Date
        let km: Int
    }

    /// Warn from this many km before the target.
    static let warnKm = 500

    /// A morning at 9.
    let fireDate: Date
    /// Km left at the last reading; negative once past the target.
    let kmLeft: Int
    /// The last reading was still far enough from the target; the date is a guess.
    let isEstimate: Bool

    /// Nil when there is nothing to warn about yet, or no way to tell.
    static func plan(targetKm: Int, readings: [Reading], now: Date = .now, calendar: Calendar = .current) -> KmAlert? {
        guard let last = readings.max(by: { ($0.km, $0.date) < ($1.km, $1.date) }),
              let nextMorning = calendar.nextDate(after: now, matching: DateComponents(hour: 9), matchingPolicy: .nextTime)
        else { return nil }
        let left = targetKm - last.km
        if left <= warnKm {
            return KmAlert(fireDate: nextMorning, kmLeft: left, isEstimate: false)
        }
        guard let perDay = kmPerDay(readings, last: last) else { return nil }
        let days = Double(left - warnKm) / perDay
        // Too far ahead to mean anything. The next reading plans it again.
        guard days < 365,
              let day = calendar.date(byAdding: .day, value: Int(days), to: last.date),
              let morning = calendar.date(bySettingHour: 9, minute: 0, second: 0, of: day)
        else { return nil }
        return KmAlert(fireDate: max(morning, nextMorning), kmLeft: left, isEstimate: true)
    }

    /// Average over the last two months of readings, or over all of them when those
    /// are too close together to say anything.
    static func kmPerDay(_ readings: [Reading], last: Reading) -> Double? {
        let day = 86_400.0
        let earlier = readings.filter { $0.date < last.date && $0.km < last.km }
        let recent = earlier.filter { $0.date >= last.date.addingTimeInterval(-60 * day) }
        for group in [recent, earlier] {
            guard let first = group.min(by: { $0.date < $1.date }) else { continue }
            let days = last.date.timeIntervalSince(first.date) / day
            if days >= 3 { return Double(last.km - first.km) / days }
        }
        return nil
    }
}
