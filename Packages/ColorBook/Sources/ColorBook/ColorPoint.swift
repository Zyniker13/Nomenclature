import Foundation

/// A color's place in the OKLab color space, in whole numbers.
///
/// Rules compare these integers, never floating-point values, so every device reaches the same result.
/// Lightness, `a`, `b`, and chroma are in ten-thousandths (10,000 is 1.0). Hue is in hundredths of a
/// degree, from 0 up to but not including 36,000.
public struct ColorPoint: Hashable, Sendable {
    public let lightness: Int
    public let a: Int
    public let b: Int
    /// How bold the color is: 0 is a pure gray.
    public let chroma: Int
    /// The angle on the color wheel. It means little when `isNearGray` is true.
    public let hue: Int

    public static let fullTurn = 36_000
    /// Below this chroma, the eye reads a color as gray and its hue is not a fair clue.
    public static let nearGrayChroma = 250

    public init(lightness: Int, a: Int, b: Int, chroma: Int, hue: Int) {
        self.lightness = lightness
        self.a = a
        self.b = b
        self.chroma = chroma
        self.hue = hue
    }

    public var isNearGray: Bool { chroma < Self.nearGrayChroma }

    /// This color's lightness minus the other's: positive when this one is lighter.
    public func lightnessDifference(from other: ColorPoint) -> Int { lightness - other.lightness }

    /// This color's chroma minus the other's: positive when this one is bolder.
    public func chromaDifference(from other: ColorPoint) -> Int { chroma - other.chroma }

    /// The shortest turn from the other color's hue to this one, from -18,000 to 18,000. Positive runs
    /// red, orange, yellow, green, blue, purple. A half turn is always 18,000.
    public func hueDifference(from other: ColorPoint) -> Int {
        let turn = (hue - other.hue) % Self.fullTurn
        let positive = turn < 0 ? turn + Self.fullTurn : turn
        return positive > Self.fullTurn / 2 ? positive - Self.fullTurn : positive
    }

    /// The square of the straight-line distance, for comparing which of two colors is nearer.
    public func squaredDistance(to other: ColorPoint) -> Int {
        let dl = lightness - other.lightness
        let da = a - other.a
        let db = b - other.b
        return dl * dl + da * da + db * db
    }

    /// The straight-line distance in ten-thousandths, rounded down. Two colors 200 apart are hard to
    /// tell apart side by side; 400 apart is comfortable.
    public func distance(to other: ColorPoint) -> Int { Self.integerSquareRoot(squaredDistance(to: other)) }

    /// How much nearer this color is to `first` than to `second`: positive when `first` is nearer.
    public func nearness(to first: ColorPoint, over second: ColorPoint) -> Int {
        distance(to: second) - distance(to: first)
    }

    static func integerSquareRoot(_ value: Int) -> Int {
        guard value > 0 else { return 0 }
        var root = Int(Double(value).squareRoot())
        while root * root > value { root -= 1 }
        while (root + 1) * (root + 1) <= value { root += 1 }
        return root
    }
}

extension ColorPoint: Codable {
    /// Written as `[lightness, a, b, chroma, hue]`, which keeps a book small and easy to read.
    public init(from decoder: any Decoder) throws {
        var values = try decoder.unkeyedContainer()
        self.init(
            lightness: try values.decode(Int.self), a: try values.decode(Int.self), b: try values.decode(Int.self),
            chroma: try values.decode(Int.self), hue: try values.decode(Int.self))
    }

    public func encode(to encoder: any Encoder) throws {
        var values = encoder.unkeyedContainer()
        for value in [lightness, a, b, chroma, hue] { try values.encode(value) }
    }
}
