import SwiftUI
import AppKit

/// Parse the first number out of a CSS value ("16px" → 16, "normal" → 0).
func cssNumber(_ s: String) -> Double {
    let scanner = Scanner(string: s)
    _ = scanner.scanUpToCharacters(from: CharacterSet(charactersIn: "-0123456789."))
    return scanner.scanDouble() ?? 0
}

/// Format a number as a CSS length ("12px", "1.25px").
func cssLength(_ v: Double, unit: String = "px") -> String {
    if v == v.rounded() {
        return "\(Int(v))\(unit)"
    }
    var s = String(format: "%.2f", v)
    while s.hasSuffix("0") { s.removeLast() }
    if s.hasSuffix(".") { s.removeLast() }
    return s + unit
}

enum CSSColor {
    /// Handles the forms WebKit computed styles actually produce (rgb/rgba)
    /// plus #hex for values the user typed themselves.
    static func parse(_ value: String) -> Color? {
        let s = value.trimmingCharacters(in: .whitespaces).lowercased()
        if s.isEmpty { return nil }
        if s == "transparent" {
            return Color(.sRGB, red: 0, green: 0, blue: 0, opacity: 0)
        }
        if s.hasPrefix("#") {
            return parseHex(String(s.dropFirst()))
        }
        if s.hasPrefix("rgb") {
            var nums: [Double] = []
            let scanner = Scanner(string: s)
            while !scanner.isAtEnd {
                _ = scanner.scanUpToCharacters(from: CharacterSet(charactersIn: "-0123456789."))
                if let d = scanner.scanDouble() {
                    nums.append(d)
                    _ = scanner.scanString("%")
                } else {
                    break
                }
            }
            guard nums.count >= 3 else { return nil }
            let a = nums.count >= 4 ? min(max(nums[3], 0), 1) : 1
            return Color(.sRGB,
                         red: min(max(nums[0] / 255, 0), 1),
                         green: min(max(nums[1] / 255, 0), 1),
                         blue: min(max(nums[2] / 255, 0), 1),
                         opacity: a)
        }
        return nil
    }

    private static func parseHex(_ hex: String) -> Color? {
        var digits = hex
        if digits.count == 3 || digits.count == 4 {
            digits = digits.map { "\($0)\($0)" }.joined()
        }
        guard digits.count == 6 || digits.count == 8,
              let raw = UInt64(digits, radix: 16) else { return nil }
        if digits.count == 6 {
            return Color(.sRGB,
                         red: Double((raw >> 16) & 0xFF) / 255,
                         green: Double((raw >> 8) & 0xFF) / 255,
                         blue: Double(raw & 0xFF) / 255,
                         opacity: 1)
        }
        return Color(.sRGB,
                     red: Double((raw >> 24) & 0xFF) / 255,
                     green: Double((raw >> 16) & 0xFF) / 255,
                     blue: Double((raw >> 8) & 0xFF) / 255,
                     opacity: Double(raw & 0xFF) / 255)
    }

    /// Emit #rrggbb when opaque, rgba(...) otherwise — pasteable, familiar CSS.
    static func format(_ color: Color) -> String {
        guard let ns = NSColor(color).usingColorSpace(.sRGB) else { return "#000000" }
        let r = Int((ns.redComponent * 255).rounded())
        let g = Int((ns.greenComponent * 255).rounded())
        let b = Int((ns.blueComponent * 255).rounded())
        let a = ns.alphaComponent
        if a >= 0.999 {
            return String(format: "#%02x%02x%02x", r, g, b)
        }
        var alpha = String(format: "%.2f", a)
        while alpha.hasSuffix("0") { alpha.removeLast() }
        if alpha.hasSuffix(".") { alpha.removeLast() }
        return "rgba(\(r), \(g), \(b), \(alpha))"
    }
}
