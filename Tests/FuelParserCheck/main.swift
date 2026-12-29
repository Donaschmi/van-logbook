// Quick check of the fuel/odometer text parser, outside Xcode:
//   swiftc VanLogbook/Services/FuelTextParser.swift Tests/FuelParserCheck/main.swift -o /tmp/fuelcheck && /tmp/fuelcheck
import Foundation

var failures = 0
func check(_ name: String, _ condition: Bool) {
    print(condition ? "ok   \(name)" : "FAIL \(name)")
    if !condition { failures += 1 }
}
func near(_ a: Double?, _ b: Double) -> Bool { a.map { abs($0 - b) < 0.005 } ?? false }

// Pump screen, labels above values.
let pump = FuelTextParser.parse(lines: ["$ SALE", "80.00", "LITRES", "28.59", "PRICE/L", "2.799"])
check("pump total", near(pump.total, 80.00))
check("pump litres", near(pump.litres, 28.59))
check("pump price", near(pump.pricePerLitre, 2.799))
check("pump consistent", pump.consistent)

// Receipt with cents per litre and noise (GST, date, time).
let receipt = FuelTextParser.parse(lines: [
    "Z Energy Tekapo", "Pump 3 Diesel", "32.15 L @ 219.9 c/L", "TOTAL $70.70", "GST INCL 9.22", "20/12/2026 14:32",
])
check("receipt total", near(receipt.total, 70.70))
check("receipt litres", near(receipt.litres, 32.15))
check("receipt price", near(receipt.pricePerLitre, 2.199))
check("receipt consistent", receipt.consistent)

// Petrol: the octane number (91, 95) must not be read as a price or an amount.
let petrol = FuelTextParser.parse(lines: [
    "Pump 5 Unleaded 91", "40.12 L @ 265.9 c/L", "TOTAL $106.68", "GST INCL 13.91",
])
check("petrol total", near(petrol.total, 106.68))
check("petrol litres", near(petrol.litres, 40.12))
check("petrol price", near(petrol.pricePerLitre, 2.659))
check("petrol consistent", petrol.consistent)

// Unlabelled LCD digits in a column.
let lcd = FuelTextParser.parse(lines: ["61.45", "22.35", "2.749"])
check("lcd total", near(lcd.total, 61.45))
check("lcd litres", near(lcd.litres, 22.35))

// Only a total visible: fill what we can, flag as not consistent.
let partial = FuelTextParser.parse(lines: ["TOTAL $55.00"])
check("partial total", near(partial.total, 55))
check("partial not consistent", !partial.consistent)

check("odometer labelled", FuelTextParser.odometer(lines: ["ODO 245123 km", "TRIP 123.4"]) == 245123)
check("odometer spaced", FuelTextParser.odometer(lines: ["245 123"]) == 245123)

print(failures == 0 ? "All checks passed" : "\(failures) check(s) failed")
exit(failures == 0 ? 0 : 1)
