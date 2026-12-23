import Foundation

/// Reproduzierbarer Zufall (SplitMix64): gleiche Eingaben ergeben denselben Plan.
public struct SeededRandom: RandomNumberGenerator, Sendable {
    private var state: UInt64

    public init(seed: UInt64) { state = seed }

    public mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    public mutating func unit() -> Double { Double(next() >> 11) / Double(1 << 53) }
}

public extension Comparable {
    func clamped(to range: ClosedRange<Self>) -> Self { min(max(self, range.lowerBound), range.upperBound) }
}

public extension Double {
    /// Rundet auf ein Vielfaches von `step`.
    func rounded(toStep step: Double, rule: FloatingPointRoundingRule = .toNearestOrAwayFromZero) -> Double {
        guard step > 0 else { return self }
        return (self / step).rounded(rule) * step
    }
}

public extension Collection where Element == Double {
    var mean: Double? { isEmpty ? nil : reduce(0, +) / Double(count) }

    var median: Double? {
        guard !isEmpty else { return nil }
        let s = sorted()
        return s.count % 2 == 1 ? s[s.count / 2] : (s[s.count / 2 - 1] + s[s.count / 2]) / 2
    }
}

/// Zahlen in deutscher Schreibweise, unabhängig von der Gerätesprache einheitlich.
public enum Fmt {
    /// Höchstens `digits` Nachkommastellen, überflüssige Nullen entfallen: 62,5 · 60 · 1.250
    public static func number(_ value: Double, digits: Int = 1) -> String {
        guard value.isFinite else { return "–" }
        let factor = pow(10, Double(digits))
        let rounded = (abs(value) * factor).rounded() / factor
        let whole = Int(rounded.rounded(.towardZero))
        var text = grouped(whole)
        if digits > 0 {
            var fraction = String(format: "%.\(digits)f", rounded - Double(whole)).dropFirst(2)
            while fraction.last == "0" { fraction = fraction.dropLast() }
            if !fraction.isEmpty { text += "," + fraction }
        }
        return value < 0 && rounded != 0 ? "−" + text : text
    }

    public static func kg(_ value: Double) -> String { number(value, digits: 2) + " kg" }

    /// 45 → „45 s“, 90 → „1:30“
    public static func seconds(_ value: Int) -> String {
        value < 60 ? "\(value) s" : String(format: "%d:%02d", value / 60, value % 60)
    }

    /// 65 → „1 Std. 5 Min.“
    public static func minutes(_ value: Int) -> String {
        guard value >= 60 else { return "\(value) Min." }
        return value % 60 == 0 ? "\(value / 60) Std." : "\(value / 60) Std. \(value % 60) Min."
    }

    private static func grouped(_ value: Int) -> String {
        let digits = String(value)
        guard digits.count > 3 else { return digits }
        var out = ""
        for (i, ch) in digits.enumerated() {
            if i > 0, (digits.count - i) % 3 == 0 { out.append(".") }
            out.append(ch)
        }
        return out
    }

    /// „Brust, Schultern und Trizeps“
    public static func list(_ items: [String]) -> String {
        guard let last = items.last, items.count > 1 else { return items.first ?? "" }
        return items.dropLast().joined(separator: ", ") + " und " + last
    }
}

public extension String {
    /// Vergleichsform für die Suche: klein, ohne Akzente, ß → ss, nur Buchstaben und Ziffern.
    var searchFolded: String {
        var out = String.UnicodeScalarView()
        var pendingSpace = false
        for scalar in lowercased().decomposedStringWithCanonicalMapping.unicodeScalars {
            switch scalar.value {
            case 0x300 ... 0x36F: continue
            case 0xDF:
                if pendingSpace { out.append(" "); pendingSpace = false }
                out.append("s"); out.append("s")
            case 0x30 ... 0x39, 0x61 ... 0x7A:
                if pendingSpace, !out.isEmpty { out.append(" ") }
                pendingSpace = false
                out.append(scalar)
            default:
                if CharacterSet.letters.contains(scalar) {
                    if pendingSpace, !out.isEmpty { out.append(" ") }
                    pendingSpace = false
                    out.append(scalar)
                } else {
                    pendingSpace = true
                }
            }
        }
        return String(out)
    }
}
