import ColorBook

/// One line of a letter: how the specimen compares with colors on the shared card.
public enum Comparison: Codable, Hashable, Sendable {
    case lighter(than: Int)
    case darker(than: Int)
    case bolder(than: Int)
    case duller(than: Int)
    case nearer(to: Int, than: Int)

    /// The colors the comparison names.
    public var references: [Int] {
        switch self {
        case .lighter(let number), .darker(let number), .bolder(let number), .duller(let number): [number]
        case .nearer(let near, let far): [near, far]
        }
    }

    /// How far the comparison is from being a tie, for a specimen of this color. Positive means it is so.
    public func strength(for color: ColorPoint) -> Int {
        switch self {
        case .lighter(let number): color.lightnessDifference(from: Book.point(number))
        case .darker(let number): -color.lightnessDifference(from: Book.point(number))
        case .bolder(let number): color.chromaDifference(from: Book.point(number))
        case .duller(let number): -color.chromaDifference(from: Book.point(number))
        case .nearer(let near, let far): color.nearness(to: Book.point(near), over: Book.point(far))
        }
    }

    public func verdict(for color: ColorPoint) -> Verdict {
        let strength = strength(for: color)
        if strength >= Self.margin { return .so }
        return strength <= -Self.margin ? .notSo : .tooClose
    }

    /// Differences smaller than this are too fine for the eye to trust, so no letter may rest on one.
    public static let margin = 300

    public enum Verdict: String, Codable, Sendable {
        case so, tooClose, notSo
    }

    /// Every comparison that can be drawn from a card.
    public static func all(from card: [Int]) -> [Comparison] {
        let single = card.flatMap { [lighter(than: $0), darker(than: $0), bolder(than: $0), duller(than: $0)] }
        return single + card.flatMap { near in card.filter { $0 != near }.map { nearer(to: near, than: $0) } }
    }
}

/// What the Collector writes about one specimen: up to three comparisons.
public struct Letter: Codable, Hashable, Sendable {
    public static let limit = 3
    public var comparisons: [Comparison]

    public init(_ comparisons: [Comparison]) { self.comparisons = comparisons }

    /// Whether a color could be the one described. Near ties count as possible, because a careful reader can't rule
    /// them out by eye.
    public func allows(_ color: ColorPoint) -> Bool {
        comparisons.allSatisfy { $0.verdict(for: color) != .notSo }
    }
}
