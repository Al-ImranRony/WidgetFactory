import SwiftUI

/// A colour parsed from a hex string: `RGB`, `RRGGBB` or `RRGGBBAA`, with or without a leading `#`.
public struct HexColor: Equatable, Sendable {
    public let red: Double
    public let green: Double
    public let blue: Double
    public let alpha: Double

    public init?(_ string: String) {
        var hex = string.trimmingCharacters(in: .whitespacesAndNewlines)
        if hex.hasPrefix("#") { hex.removeFirst() }
        guard hex.allSatisfy(\.isHexDigit) else { return nil }

        if hex.count == 3 {
            // Shorthand: each digit is doubled, so `#0AF` is `#00AAFF`.
            hex = hex.map { "\($0)\($0)" }.joined()
        }
        guard hex.count == 6 || hex.count == 8, let value = UInt64(hex, radix: 16) else { return nil }

        func channel(_ shift: UInt64) -> Double {
            Double((value >> shift) & 0xFF) / 255
        }
        if hex.count == 6 {
            red = channel(16)
            green = channel(8)
            blue = channel(0)
            alpha = 1
        } else {
            red = channel(24)
            green = channel(16)
            blue = channel(8)
            alpha = channel(0)
        }
    }
}

extension Color {
    /// Creates a colour from a hex string, using `fallback` when the string cannot be parsed.
    public init(hex: String, fallback: Color = .accentColor) {
        if let parsed = HexColor(hex) {
            self.init(.sRGB, red: parsed.red, green: parsed.green, blue: parsed.blue, opacity: parsed.alpha)
        } else {
            self = fallback
        }
    }
}
