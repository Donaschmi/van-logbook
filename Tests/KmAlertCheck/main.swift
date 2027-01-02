// Quick check of when the kilometre warnings fire, outside Xcode:
//   swiftc VanLogbook/Services/KmAlert.swift Tests/KmAlertCheck/main.swift -o /tmp/kmcheck && /tmp/kmcheck
import Foundation

var failures = 0
func check(_ name: String, _ condition: Bool) {
    print(condition ? "ok   \(name)" : "FAIL \(name)")
    if !condition { failures += 1 }
}

var calendar = Calendar(identifier: .gregorian)
calendar.timeZone = TimeZone(identifier: "Pacific/Auckland")!
func at(_ day: Int, _ hour: Int = 12) -> Date {
    calendar.date(from: DateComponents(year: 2027, month: 1, day: day, hour: hour))!
}
func reading(_ day: Int, _ km: Int) -> KmAlert.Reading { KmAlert.Reading(date: at(day), km: km) }
func plan(_ target: Int, _ readings: [KmAlert.Reading], now: Date) -> KmAlert? {
    KmAlert.plan(targetKm: target, readings: readings, now: now, calendar: calendar)
}

check("no readings", plan(1000, [], now: at(1)) == nil)
check("one far reading can't be estimated", plan(5000, [reading(1, 1000)], now: at(1)) == nil)
check("close: next morning", plan(1400, [reading(1, 1000)], now: at(1))
      == KmAlert(fireDate: at(2, 9), kmLeft: 400, isEstimate: false))
check("close, before 9: same morning", plan(1400, [reading(1, 1000)], now: at(2, 7))?.fireDate == at(2, 9))
check("past the target", plan(950, [reading(1, 1000)], now: at(1))?.kmLeft == -50)

// 100 km a day, 1,500 km left: 1,000 km until the warning, so 10 days after the reading.
let steady = [reading(1, 1000), reading(6, 1500), reading(11, 2000)]
check("estimate", plan(3500, steady, now: at(11)) == KmAlert(fireDate: at(21, 9), kmLeft: 1500, isEstimate: true))
check("estimated day already past: next morning", plan(3500, steady, now: at(25))?.fireDate == at(26, 9))
check("readings in any order", plan(3500, steady.reversed(), now: at(11))?.fireDate == at(21, 9))
check("two readings on one day say nothing", plan(3500, [reading(1, 1000), reading(1, 1000)], now: at(1)) == nil)
check("more than a year away", plan(90_000, steady, now: at(11)) == nil)

print(failures == 0 ? "All good" : "\(failures) failed")
exit(failures == 0 ? 0 : 1)
