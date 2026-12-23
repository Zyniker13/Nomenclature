import Foundation

/// A screen color, eight bits a channel. In JSON it is a string such as `"#335185"`.
public struct SRGB: Hashable, Sendable {
    public let red: UInt8
    public let green: UInt8
    public let blue: UInt8

    public init(red: UInt8, green: UInt8, blue: UInt8) {
        self.red = red
        self.green = green
        self.blue = blue
    }

    /// Reads `#rrggbb`, with or without the number sign.
    public init?(hex: String) {
        let digits = hex.hasPrefix("#") ? String(hex.dropFirst()) : hex
        guard digits.utf8.count == 6, digits.allSatisfy(\.isHexDigit), let value = UInt32(digits, radix: 16) else {
            return nil
        }
        self.init(
            red: UInt8(value >> 16), green: UInt8((value >> 8) & 0xFF), blue: UInt8(value & 0xFF))
    }

    public var hex: String {
        let digits = [red, green, blue].map { channel -> String in
            let text = String(channel, radix: 16)
            return text.count == 1 ? "0" + text : text
        }
        return "#" + digits.joined()
    }

    /// This color in OKLab. It uses floating-point math, so rules should compare the points stored in a
    /// book; use this for colors made while the game runs, and for drawing.
    public var point: ColorPoint {
        let lab = oklab
        let lightness = Int((lab.lightness * 10_000).rounded())
        let a = Int((lab.a * 10_000).rounded())
        let b = Int((lab.b * 10_000).rounded())
        let chroma = Int((Double(a * a + b * b)).squareRoot().rounded())
        guard chroma > 0 else { return ColorPoint(lightness: lightness, a: a, b: b, chroma: 0, hue: 0) }
        let degrees = atan2(Double(b), Double(a)) * 180 / .pi
        let hue = (Int((degrees * 100).rounded()) + ColorPoint.fullTurn) % ColorPoint.fullTurn
        return ColorPoint(lightness: lightness, a: a, b: b, chroma: chroma, hue: hue)
    }

    public var oklab: OKLab {
        let r = Self.linear(red)
        let g = Self.linear(green)
        let b = Self.linear(blue)
        let long = cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b)
        let medium = cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b)
        let short = cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b)
        return OKLab(
            lightness: 0.2104542553 * long + 0.7936177850 * medium - 0.0040720468 * short,
            a: 1.9779984951 * long - 2.4285922050 * medium + 0.4505937099 * short,
            b: 0.0259040371 * long + 0.7827717662 * medium - 0.8086757660 * short)
    }

    /// WCAG relative luminance, for choosing readable text over this color.
    public var luminance: Double {
        0.2126 * Self.linear(red) + 0.7152 * Self.linear(green) + 0.0722 * Self.linear(blue)
    }

    /// WCAG contrast ratio, from 1 to 21.
    public func contrast(with other: SRGB) -> Double {
        let high = max(luminance, other.luminance)
        let low = min(luminance, other.luminance)
        return (high + 0.05) / (low + 0.05)
    }

    static func linear(_ channel: UInt8) -> Double {
        let value = Double(channel) / 255
        return value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
    }

    static func encoded(_ value: Double) -> UInt8 {
        let clipped = min(max(value, 0), 1)
        let channel = clipped <= 0.0031308 ? clipped * 12.92 : 1.055 * pow(clipped, 1 / 2.4) - 0.055
        return UInt8((channel * 255).rounded())
    }
}

extension SRGB: Codable {
    public init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        let text = try container.decode(String.self)
        guard let color = SRGB(hex: text) else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "\(text) is not a color")
        }
        self = color
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(hex)
    }
}

/// OKLab in floating point, for drawing and for mixing colors.
public struct OKLab: Hashable, Sendable {
    public var lightness: Double
    public var a: Double
    public var b: Double

    public init(lightness: Double, a: Double, b: Double) {
        self.lightness = lightness
        self.a = a
        self.b = b
    }

    public init(_ point: ColorPoint) {
        self.init(lightness: Double(point.lightness) / 10_000, a: Double(point.a) / 10_000, b: Double(point.b) / 10_000)
    }

    /// The nearest screen color. A color outside sRGB is clipped, so check `isInSRGB` when it matters.
    public var srgb: SRGB {
        let rgb = linearRGB
        return SRGB(red: SRGB.encoded(rgb.0), green: SRGB.encoded(rgb.1), blue: SRGB.encoded(rgb.2))
    }

    public var isInSRGB: Bool {
        let rgb = linearRGB
        return [rgb.0, rgb.1, rgb.2].allSatisfy { $0 >= -0.0005 && $0 <= 1.0005 }
    }

    /// The color part of the way from this one to another: 0 is this one, and 1 is the other.
    public func mixed(with other: OKLab, amount: Double) -> OKLab {
        OKLab(
            lightness: lightness + (other.lightness - lightness) * amount, a: a + (other.a - a) * amount,
            b: b + (other.b - b) * amount)
    }

    private var linearRGB: (Double, Double, Double) {
        let long = lightness + 0.3963377774 * a + 0.2158037573 * b
        let medium = lightness - 0.1055613458 * a - 0.0638541728 * b
        let short = lightness - 0.0894841775 * a - 1.2914855480 * b
        let l = long * long * long
        let m = medium * medium * medium
        let s = short * short * short
        return (
            4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s,
            -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s,
            -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s
        )
    }
}
