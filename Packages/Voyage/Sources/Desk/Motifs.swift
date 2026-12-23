/// The things a specimen's color can come home on. A motif is drawn in code, and says nothing about the color's name.
public enum Motif: String, CaseIterable, Sendable {
    case feather, egg, leaf, shell, crystal, butterfly, beetle, petal

    /// The motif for a specimen. It depends on the stop and the place alone, so it can't give a clue.
    public static func at(stop: Int, index: Int) -> Motif { allCases[(stop * 3 + index) % allCases.count] }

    /// The silhouette, in a box 100 units square, as an SVG path of M, L, C, and Z.
    public var silhouette: String {
        switch self {
        case .feather:
            """
            M 11 95 L 25 75 C 23 66 25 58 29 50 L 34 54 L 34 41 C 46 24 64 11 90 5 C 91 19 87 32 80 43 L 69 45 L 74 51 \
            C 63 66 48 75 31 79 L 16 98 Z
            """
        case .egg:
            "M 50 6 C 72 6 84 40 84 60 C 84 81 69 94 50 94 C 31 94 16 81 16 60 C 16 40 28 6 50 6 Z"
        case .leaf:
            "M 50 4 C 84 28 88 62 53 84 L 53 97 L 47 97 L 47 84 C 12 62 16 28 50 4 Z"
        case .shell:
            """
            M 42 92 L 38 80 C 16 72 4 52 8 34 C 12 28 18 26 23 28 C 26 18 33 13 40 16 C 43 8 57 8 60 16 \
            C 67 13 74 18 77 28 C 82 26 88 28 92 34 C 96 52 84 72 62 80 L 58 92 Z
            """
        case .crystal: "M 38 6 L 62 12 L 74 30 L 74 80 L 56 95 L 30 88 L 22 72 L 22 24 Z"
        case .butterfly:
            """
            M 50 30 C 60 8 88 4 95 14 C 98 32 88 50 70 53 C 84 58 86 78 74 88 C 62 92 54 78 50 64 \
            C 46 78 38 92 26 88 C 14 78 16 58 30 53 C 12 50 2 32 5 14 C 12 4 40 8 50 30 Z
            """
        case .beetle:
            """
            M 50 6 C 60 6 66 12 66 20 C 76 24 80 32 79 38 C 88 58 80 86 50 96 C 20 86 12 58 21 38 \
            C 20 32 24 24 34 20 C 34 12 40 6 50 6 Z
            """
        case .petal:
            """
            M 50 38 C 34 22 40 4 50 4 C 60 4 66 22 50 38 L 62 38 C 72 18 90 20 94 30 C 97 40 82 52 62 46 L 62 50 \
            C 84 56 88 74 80 82 C 71 88 56 76 56 57 L 44 57 C 44 76 29 88 20 82 C 12 74 16 56 38 50 L 38 46 \
            C 18 52 3 40 6 30 C 10 20 28 18 38 38 Z
            """
        }
    }

    /// Fine lines drawn over the silhouette.
    public var detail: String {
        switch self {
        case .feather:
            """
            M 15 95 C 34 66 56 38 86 9 M 37 65 L 40 52 M 45 54 L 48 38 M 54 43 L 58 27 M 64 32 L 69 18 M 41 61 L 56 58 \
            M 50 49 L 65 46 M 59 38 L 76 34 M 69 27 L 83 22
            """
        case .egg: "M 34 40 C 36 28 41 19 47 16"
        case .leaf:
            "M 50 10 L 50 84 M 50 34 L 66 24 M 50 34 L 34 24 M 50 52 L 73 40 M 50 52 L 27 40 M 50 70 L 70 60 M 50 70 L 30 60"
        case .shell: "M 48 84 L 23 28 M 49 82 L 40 16 M 51 82 L 60 16 M 52 84 L 77 28 M 38 80 L 62 80"
        case .crystal: "M 22 24 L 46 32 L 74 30 M 46 32 L 38 6 M 46 32 L 48 82 M 22 72 L 48 82 L 74 80 M 48 82 L 56 95"
        case .butterfly:
            "M 50 26 L 50 72 M 50 36 L 84 18 M 50 40 L 78 40 M 50 36 L 16 18 M 50 40 L 22 40 M 50 54 L 72 74 M 50 54 L 28 74"
        case .beetle: "M 34 20 C 42 25 58 25 66 20 M 21 38 C 38 44 62 44 79 38 M 50 42 L 50 95 M 35 50 L 37 80 M 65 50 L 63 80"
        case .petal:
            """
            M 50 34 L 50 16 M 63 42 L 84 33 M 57 58 L 72 74 M 43 58 L 28 74 M 37 42 L 16 33 \
            M 43 47 C 43 38 57 38 57 47 C 57 56 43 56 43 47
            """
        }
    }
}

/// A path the app can draw.
public enum PenStroke: Hashable, Sendable {
    public struct Point: Hashable, Sendable {
        public let x: Double
        public let y: Double
    }
    case move(Point)
    case line(Point)
    case curve(Point, Point, to: Point)
    case close

    /// Reads a path of absolute M, L, C, and Z commands, or nil when it is anything else.
    public static func path(_ text: String) -> [PenStroke]? {
        var words = text.split(separator: " ")[...]
        var strokes: [PenStroke] = []
        func point() -> Point? {
            guard words.count >= 2, let x = Double(words.removeFirst()), let y = Double(words.removeFirst()) else { return nil }
            return Point(x: x, y: y)
        }
        while let command = words.popFirst() {
            switch command {
            case "M":
                guard let end = point() else { return nil }
                strokes.append(.move(end))
            case "L":
                guard let end = point() else { return nil }
                strokes.append(.line(end))
            case "C":
                guard let first = point(), let second = point(), let end = point() else { return nil }
                strokes.append(.curve(first, second, to: end))
            case "Z": strokes.append(.close)
            default: return nil
            }
        }
        return strokes.isEmpty ? nil : strokes
    }
}
