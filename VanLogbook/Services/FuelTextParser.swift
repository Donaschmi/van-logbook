import Foundation

/// What we could read off a pump screen or fuel receipt.
struct FuelReading: Equatable {
    var total: Double?
    var litres: Double?
    var pricePerLitre: Double?
    /// true when litres × price matched the total, so all three are very likely right.
    var consistent = false
}

/// Turns OCR text into fuel numbers. Pure Foundation so it can be tested anywhere.
///
/// Strategy: collect every number, note which label words sit on the same line or
/// the line above, then look for three numbers where litres × price ≈ total.
/// Labels break ties. If no triple matches, fall back to labels alone.
enum FuelTextParser {
    enum Role: CaseIterable { case total, litres, price }

    struct Candidate {
        let value: Double
        let hasDecimals: Bool
        let roles: Set<Role>
    }

    static func parse(lines: [String]) -> FuelReading {
        let candidates = extractCandidates(lines)
        if let best = bestTriple(candidates) { return best }
        return labelsOnly(candidates)
    }

    /// Odometer from a dashboard photo: the longest whole number of 4–7 digits,
    /// preferring one next to "km" or "odo".
    static func odometer(lines: [String]) -> Int? {
        var best: (value: Int, score: Int)?
        for line in lines {
            let lower = line.lowercased()
            let labelled = lower.contains("km") || lower.contains("odo")
            for match in matches(of: #"(?<![\d.,])\d[\d ]{2,8}\d(?![\d.,])"#, in: line) {
                let digits = match.filter(\.isNumber)
                guard (4...7).contains(digits.count), let value = Int(digits) else { continue }
                let score = digits.count * 10 + (labelled ? 100 : 0)
                if best == nil || score > best!.score || (score == best!.score && value > best!.value) {
                    best = (value, score)
                }
            }
        }
        return best?.value
    }

    // MARK: - Internals

    static func extractCandidates(_ lines: [String]) -> [Candidate] {
        var result: [Candidate] = []
        var previousRoles: Set<Role> = []
        for line in lines {
            let roles = labelRoles(in: line)
            let numbers = matches(of: #"\d{1,4}(?:[.,]\d{1,3})?"#, in: line)
            // A label on its own line usually names the number just below it.
            let effective = numbers.isEmpty ? roles : roles.union(previousRoles)
            for raw in numbers {
                let normal = raw.replacingOccurrences(of: ",", with: ".")
                guard let value = Double(normal), value > 0 else { continue }
                result.append(Candidate(value: value, hasDecimals: normal.contains("."), roles: effective))
            }
            previousRoles = numbers.isEmpty ? roles : []
        }
        return result
    }

    static func labelRoles(in line: String) -> Set<Role> {
        let l = " " + line.lowercased() + " "
        var roles: Set<Role> = []
        let priceWords = ["/l", "per l", "c/l", "¢", "price", "unit", "cpl", "$/"]
        if priceWords.contains(where: l.contains) { roles.insert(.price) }
        let litreWords = ["litre", "liter", "ltr", " lt", " l ", "volume", "qty", "quantity"]
        if litreWords.contains(where: l.contains) || l.range(of: #"\d\s?l\b"#, options: .regularExpression) != nil {
            roles.insert(.litres)
        }
        let totalWords = ["sale", "total", "amount", "nzd", "eftpos", "paid", "$"]
        if totalWords.contains(where: l.contains) && !roles.contains(.price) { roles.insert(.total) }
        return roles
    }

    /// Price as $/L: accepts 1.00–5.00 $/L or 100–500 c/L.
    static func normalisedPrice(_ v: Double) -> Double? {
        if (0.8...5).contains(v) { return v }
        if (80...500).contains(v) { return v / 100 }
        return nil
    }

    static func bestTriple(_ c: [Candidate]) -> FuelReading? {
        var best: (reading: FuelReading, score: Double)?
        for (ti, t) in c.enumerated() where (1...800).contains(t.value) {
            for (li, l) in c.enumerated() where li != ti && (0.5...250).contains(l.value) {
                for (pi, p) in c.enumerated() where pi != ti && pi != li {
                    guard let price = normalisedPrice(p.value) else { continue }
                    let expected = l.value * price
                    let error = abs(expected - t.value)
                    guard error <= max(0.06, t.value * 0.01) else { continue }
                    var score = 10 - error
                    if t.roles.contains(.total) { score += 3 }
                    if l.roles.contains(.litres) { score += 3 }
                    if p.roles.contains(.price) { score += 3 }
                    if t.hasDecimals { score += 1 }
                    if l.hasDecimals { score += 1 }
                    if best == nil || score > best!.score {
                        best = (FuelReading(total: t.value, litres: l.value, pricePerLitre: price, consistent: true), score)
                    }
                }
            }
        }
        return best?.reading
    }

    static func labelsOnly(_ c: [Candidate]) -> FuelReading {
        var reading = FuelReading()
        reading.total = c.filter { $0.roles.contains(.total) && (1...800).contains($0.value) }.map(\.value).max()
        reading.litres = c.first { $0.roles.contains(.litres) && (0.5...250).contains($0.value) }?.value
        reading.pricePerLitre = c.lazy.filter { $0.roles.contains(.price) }.compactMap { normalisedPrice($0.value) }.first
        // Fill in the third number from the other two.
        if reading.total == nil, let l = reading.litres, let p = reading.pricePerLitre {
            reading.total = (l * p * 100).rounded() / 100
        } else if reading.litres == nil, let t = reading.total, let p = reading.pricePerLitre, p > 0 {
            reading.litres = (t / p * 100).rounded() / 100
        } else if reading.pricePerLitre == nil, let t = reading.total, let l = reading.litres, l > 0 {
            reading.pricePerLitre = (t / l * 1000).rounded() / 1000
        }
        return reading
    }

    private static func matches(of pattern: String, in text: String) -> [String] {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
        let range = NSRange(text.startIndex..., in: text)
        return regex.matches(in: text, range: range).compactMap { Range($0.range, in: text).map { String(text[$0]) } }
    }
}
