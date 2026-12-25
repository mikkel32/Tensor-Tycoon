import Foundation

/// Deterministic, saveable RNG (SplitMix64) so a saved game replays identically.
struct GameRNG: RandomNumberGenerator, Codable, Sendable {
    var state: UInt64

    init(seed: UInt64) { state = seed == 0 ? 0x9E37_79B9_7F4A_7C15 : seed }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    mutating func unit() -> Double { Double(next() >> 11) / Double(1 << 53) }

    mutating func range(_ lo: Double, _ hi: Double) -> Double { lo + (hi - lo) * unit() }

    mutating func chance(_ p: Double) -> Bool { unit() < p }

    /// Approximately normal(0, 1) via Box–Muller.
    mutating func gaussian() -> Double {
        let u1 = max(unit(), 1e-12), u2 = unit()
        return sqrt(-2 * log(u1)) * cos(2 * .pi * u2)
    }

    mutating func pick<T>(_ items: [T]) -> T { items[Int(next() % UInt64(items.count))] }

    mutating func int(_ lo: Int, _ hi: Int) -> Int { lo + Int(next() % UInt64(max(1, hi - lo + 1))) }
}

enum Fmt {
    private static func nonFinite(_ v: Double, prefix: String = "") -> String {
        v.isNaN ? "—" : "\(v < 0 ? "−" : "")\(prefix)∞"
    }

    /// $1.23Q, $1.23T, $450K, $12.50
    static func money(_ v: Double, decimals: Int = 1) -> String {
        guard v.isFinite else { return nonFinite(v, prefix: "$") }
        let a = abs(v)
        if a < 0.005 { return "$0.00" }
        let sign = v < 0 ? "−" : ""
        switch a {
        case 1e15...: return "\(sign)$\(trim(a / 1e15, decimals))Q"
        case 1e12...: return "\(sign)$\(trim(a / 1e12, decimals))T"
        case 1e9...: return "\(sign)$\(trim(a / 1e9, decimals))B"
        case 1e6...: return "\(sign)$\(trim(a / 1e6, decimals))M"
        case 1e4...: return "\(sign)$\(trim(a / 1e3, decimals))K"
        case 100...: return "\(sign)$\(Int(a.rounded()))"
        default: return "\(sign)$\(String(format: "%.2f", a))"
        }
    }

    static func price(_ v: Double) -> String {
        guard v.isFinite else { return nonFinite(v, prefix: "$") }
        let a = abs(v)
        if a == 0 { return "$0.00" }
        if a >= 100 { return money(v) }
        if a < 0.00005 { return v > 0 ? "<$0.0001" : "$0.00" }
        let sign = v < 0 ? "−" : ""
        if a < 0.01 { return "\(sign)$" + String(format: "%.4f", a) }
        return "\(sign)$" + String(format: a < 1 ? "%.3f" : "%.2f", a)
    }

    static func trim(_ v: Double, _ decimals: Int) -> String {
        guard v.isFinite else { return nonFinite(v) }
        let d = max(0, decimals)
        var t = String(format: "%.\(d)f", v)
        if t.contains(".") {
            while t.hasSuffix("0") { t.removeLast() }
            if t.hasSuffix(".") { t.removeLast() }
        }
        if t == "-0" || t == "−0" { return "0" }
        if t.hasPrefix("-") { t = "−" + t.dropFirst() }
        return t
    }

    /// 1.2K, 3.4M, 5B, 2.1Q
    static func count(_ v: Double, decimals: Int = 1) -> String {
        guard v.isFinite else { return nonFinite(v) }
        let a = abs(v)
        let body: String
        switch a {
        case 1e15...: body = "\(trim(a / 1e15, decimals))Q"
        case 1e12...: body = "\(trim(a / 1e12, decimals))T"
        case 1e9...: body = "\(trim(a / 1e9, decimals))B"
        case 1e6...: body = "\(trim(a / 1e6, decimals))M"
        case 1e3...: body = "\(trim(a / 1e3, decimals))K"
        default: body = trim(a, a < 10 ? decimals : 0)
        }
        return (v < 0 && body != "0" ? "−" : "") + body
    }

    private static let intLock = NSLock()
    private static let intFormatter: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.locale = Locale(identifier: "en_US")
        return f
    }()

    static func int(_ v: Int) -> String {
        let raw = intLock.withLock { intFormatter.string(from: NSNumber(value: v)) } ?? "\(v)"
        return raw.hasPrefix("-") ? "−" + raw.dropFirst() : raw
    }

    /// Singular/plural label with locale-formatted integer count, e.g. `plural(3, "day")` → `"3 days"`.
    static func plural(_ count: Int, _ singular: String, _ plural: String? = nil) -> String {
        "\(int(count)) \(count == 1 ? singular : (plural ?? "\(singular)s"))"
    }

    /// Parameter counts given in billions: 0.35B -> "350M", 1750 -> "1.75T"
    static func params(_ billions: Double) -> String {
        guard billions.isFinite else { return nonFinite(billions) }
        guard billions > 0 else { return "0M" }
        if billions >= 1e6 { return "\(trim(billions / 1e6, 2))Q" }
        if billions >= 1000 { return "\(trim(billions / 1000, 2))T" }
        if billions >= 1 { return "\(trim(billions, billions < 10 ? 1 : 0))B" }
        if billions < 0.0005 { return "\(trim(billions * 1e6, 0))K" }
        return "\(trim(billions * 1000, 0))M"
    }

    /// Token counts given in trillions.
    static func tokens(_ trillions: Double) -> String {
        guard trillions.isFinite else { return nonFinite(trillions) }
        guard trillions > 0 else { return "0M" }
        if trillions >= 1000 { return "\(trim(trillions / 1000, 1))Q" }
        if trillions >= 1 { return "\(trim(trillions, 1))T" }
        if trillions >= 0.001 { return "\(trim(trillions * 1000, 0))B" }
        if trillions < 0.000001 { return "\(trim(trillions * 1e9, 0))K" }
        return "\(trim(trillions * 1e6, 0))M"
    }

    /// FLOPs as scientific: 2.1e25
    static func flops(_ v: Double) -> String {
        guard v.isFinite else { return nonFinite(v) }
        guard v > 0 else { return "0" }
        var e = floor(log10(v))
        var m = v / pow(10, e)
        guard m.isFinite else { return String(format: "%.1e", v) }
        if m >= 9.95 {
            m /= 10
            e += 1
        }
        return String(format: "%.1fe%d", m, Int(e))
    }

    /// TFLOPS → "989 TF" / "4.6 PF" / "42.5 EF" / "1.2 ZF"
    static func tflops(_ tf: Double) -> String {
        guard tf.isFinite else { return nonFinite(tf) }
        let a = abs(tf), sign = tf < 0 ? "−" : ""
        switch a {
        case 1e9...: return "\(sign)\(trim(a / 1e9, 1)) ZF"
        case 1e6...: return "\(sign)\(trim(a / 1e6, 1)) EF"
        case 1e3...: return "\(sign)\(trim(a / 1e3, 1)) PF"
        default:
            let body = trim(a, a < 10 ? 1 : 0)
            return "\(body == "0" ? "" : sign)\(body) TF"
        }
    }

    static func watts(_ w: Double) -> String {
        guard w.isFinite else { return nonFinite(w) }
        let a = abs(w), sign = w < 0 ? "−" : ""
        switch a {
        case 1e12...: return "\(sign)\(trim(a / 1e12, 2)) TW"
        case 1e9...: return "\(sign)\(trim(a / 1e9, 2)) GW"
        case 1e6...: return "\(sign)\(trim(a / 1e6, 1)) MW"
        case 1e3...: return "\(sign)\(trim(a / 1e3, 1)) kW"
        default:
            let n = Int(a.rounded())
            return "\(n == 0 ? "" : sign)\(n) W"
        }
    }

    static func pct(_ v: Double, decimals: Int = 1) -> String {
        guard v.isFinite else { return nonFinite(v) }
        let d = max(0, decimals)
        var s = String(format: "%.\(d)f", v * 100)
        if s == "-0" || (s.hasPrefix("-0.") && s.dropFirst(3).allSatisfy({ $0 == "0" })) {
            s = String(s.dropFirst())
        } else if s.hasPrefix("-") {
            s = "−" + s.dropFirst()
        }
        return s + "%"
    }

    static func score(_ v: Double) -> String {
        guard v.isFinite else { return nonFinite(v) }
        let s = String(format: "%.1f", v)
        if s == "-0.0" { return "0.0" }
        return s.hasPrefix("-") ? "−" + s.dropFirst() : s
    }

    static func odds(_ p: Double) -> String {
        guard p.isFinite else { return p.isNaN ? "—" : (p > 0 ? "100%" : "0%") }
        let x = clamp(p, 0, 1)
        if x <= 0 { return "0%" }
        if x >= 1 { return "100%" }
        if x < 0.00005 { return "<0.01%" }
        if x < 0.01 { return String(format: "%.2f%%", x * 100) }
        if x < 0.1 { return String(format: "%.1f%%", x * 100) }
        return "\(Int((x * 100).rounded()))%"
    }

    static func days(_ d: Double) -> String {
        if d.isNaN { return "—" }
        if d.isInfinite { return d < 0 ? "−∞" : "∞" }
        if d <= 0 { return "0 days" }
        if d >= 730 { return "\(trim(d / 365, 1)) yrs" }
        if d >= 60 { return "\(trim(d / 30.4, 1)) mo" }
        let n = Int(d.rounded(.up))
        return n == 1 ? "1 day" : "\(n) days"
    }

    static func memory(_ gb: Double) -> String {
        guard gb.isFinite else { return nonFinite(gb) }
        guard gb > 0 else { return "0 GB" }
        if gb >= 1e6 { return "\(trim(gb / 1e6, 1)) PB" }
        if gb >= 1000 { return "\(trim(gb / 1000, 1)) TB" }
        if gb < 1 { return "\(Int((gb * 1000).rounded())) MB" }
        return "\(trim(gb, gb < 10 ? 1 : 0)) GB"
    }
}
