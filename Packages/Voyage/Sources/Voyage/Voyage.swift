import ColorBook

/// The two seats. One sees the color, and the other has the names.
public enum Role: String, Codable, CaseIterable, Sendable {
    case collector, curator
    public var partner: Role { self == .collector ? .curator : .collector }
}

/// The Curator's one question about a specimen: is it like this example from the book?
public struct Inquiry: Codable, Hashable, Sendable {
    public let number: Int
    public let kingdom: Kingdom
    public init(number: Int, kingdom: Kingdom) {
        self.number = number
        self.kingdom = kingdom
    }
    public var example: String? { Book.entry(number).example(kingdom) }
}

/// The Collector's answer, by eye and from memory.
public enum Likeness: String, Codable, CaseIterable, Sendable {
    case same, close, farOff

    public static let sameReach = 400
    public static let closeReach = 1_300

    /// What someone who knew the example perfectly would say.
    public static func honest(for specimen: Int, about inquiry: Inquiry) -> Likeness {
        let distance = Book.point(specimen).distance(to: Book.point(inquiry.number))
        return distance <= sameReach ? .same : distance <= closeReach ? .close : .farOff
    }
}

/// How the Curator has a specimen printed: a paint from the box, over a name from the book.
public struct Plate: Codable, Hashable, Sendable {
    public let paint: Int
    public let name: Int
    public init(paint: Int, name: Int) {
        self.paint = paint
        self.name = name
    }
}

/// One stop: the specimens found there, and everything the partners wrote about them.
public struct Landfall: Codable, Hashable, Sendable {
    /// The true colors, by number. Only the Collector may see them before the plates are printed.
    public let specimens: [Int]
    /// The Curator's paint box, in no order that means anything. The page of names holds the same numbers.
    public let box: [Int]
    public internal(set) var letters: [Letter] = []
    public internal(set) var inquiries: [Inquiry?] = []
    public internal(set) var answers: [Likeness?] = []
    public internal(set) var plates: [Plate] = []

    /// The names on the Curator's open page, in the book's order.
    public var page: [Int] { box.sorted() }
}

/// The shape of a game: how many stops, how large the box is at each, and what the partners know at the start.
public struct Charter: Codable, Hashable, Sendable {
    public enum Kind: String, Codable, Sendable {
        case voyage, packet, lesson
    }
    public let kind: Kind
    public let boxes: [Int]
    public let extraKnown: Int
    public let stamps: Int

    public static let specimens = 3
    /// Eight colors, far apart, that both partners know before they sail.
    public static let firstCard = [1, 23, 66, 84, 54, 31, 40, 103]

    /// Five landfalls. The box grows as the card does.
    public static let voyage = Charter(kind: .voyage, boxes: [8, 9, 10, 11, 12], extraKnown: 0, stamps: 10)
    /// One landfall, with a fuller card: the daily packet.
    public static let packet = Charter(kind: .packet, boxes: [12], extraKnown: 6, stamps: 2)

    /// Two short landfalls with set colors, for the guide: `Voyage(lesson:)`.
    public static let lesson = Charter(kind: .lesson, boxes: [5, 5], extraKnown: 0, stamps: 2)

    /// The most a perfect pair could score.
    public var bestScore: Int { boxes.count * Self.specimens * PlateMark.best + stamps }
}

/// How one plate turned out.
public struct PlateMark: Codable, Hashable, Sendable {
    public let paintRight: Bool
    public let nameRight: Bool
    public init(paintRight: Bool, nameRight: Bool) {
        self.paintRight = paintRight
        self.nameRight = nameRight
    }
    public static let best = 3
    /// One for the paint, one for the name, and one more for both.
    public var points: Int { (paintRight ? 1 : 0) + (nameRight ? 1 : 0) + (paintRight && nameRight ? 1 : 0) }
}

/// A whole game. It holds everything, so it can be saved, sent, and resumed; each partner's screen shows only what that
/// partner may see.
public struct Voyage: Codable, Hashable, Sendable {
    public enum Phase: String, Codable, Sendable {
        /// The Collector writes a letter about each specimen.
        case writing
        /// The Curator may ask one question about each.
        case asking
        /// The Collector answers.
        case answering
        /// The Curator prints a plate for each.
        case printing
        /// The true colors are shown to both.
        case unveiled
        case home
    }

    public let seed: UInt64
    public let charter: Charter
    public internal(set) var landfalls: [Landfall]
    public internal(set) var stop = 0
    public internal(set) var phase = Phase.writing
    /// The colors both partners know, in the order they were settled.
    public internal(set) var card: [Int]
    public internal(set) var stamps: Int

    public init(seed: UInt64, charter: Charter = .voyage) {
        self.seed = seed
        self.charter = charter
        stamps = charter.stamps
        var rng = SeededRNG(seed: seed)
        var pool = rng.shuffled(Book.seaworthy.filter { !Charter.firstCard.contains($0) })
        card = Charter.firstCard
        card += Self.draw(charter.extraKnown, from: &pool, apartFrom: card)
        var known = card
        landfalls = []
        // A later specimen may sit unused in an earlier box, but a settled color never comes back.
        for size in charter.boxes {
            let specimens = Self.draw(Charter.specimens, from: &pool, apartFrom: known)
            landfalls.append(Self.landfall(specimens: specimens, size: size, known: known, rng: &rng))
            known += specimens
        }
    }

    /// A voyage with set colors at each stop, in the order given: the specimens and then the rest of the box.
    public init(lesson stops: [(specimens: [Int], others: [Int])]) {
        seed = 0
        charter = .lesson
        stamps = charter.stamps
        card = Charter.firstCard
        landfalls = stops.map { Landfall(specimens: $0.specimens, box: ($0.specimens + $0.others).sorted { $0 > $1 }) }
        precondition(landfalls.map(\.box.count) == charter.boxes, "the lesson doesn't match its charter")
    }

    public var landfall: Landfall { landfalls[stop] }

    /// Whose turn it is. Either partner may sail on from the unveiling.
    public var turn: Role? {
        switch phase {
        case .writing, .answering: .collector
        case .asking, .printing: .curator
        case .unveiled, .home: nil
        }
    }

    public func marks(at stop: Int) -> [PlateMark] {
        let landfall = landfalls[stop]
        return zip(landfall.specimens, landfall.plates).map { specimen, plate in
            PlateMark(paintRight: plate.paint == specimen, nameRight: plate.name == specimen)
        }
    }

    public var platePoints: Int { landfalls.indices.flatMap { marks(at: $0) }.map(\.points).reduce(0, +) }
    /// Points for the plates printed so far, and one for each stamp still in the drawer once home.
    public var score: Int { platePoints + (phase == .home ? stamps : 0) }
    public var standing: Standing { Standing(score: score, best: charter.bestScore) }
}

// MARK: - Dealing

extension Voyage {
    /// The least distance between two colors that can meet in a box or on the card.
    public static let leastGap = 420

    private static func isApart(_ number: Int, from others: [Int]) -> Bool {
        others.allSatisfy { Book.point(number).distance(to: Book.point($0)) >= leastGap }
    }

    private static func draw(_ count: Int, from pool: inout [Int], apartFrom others: [Int]) -> [Int] {
        var drawn: [Int] = []
        for number in pool where drawn.count < count && isApart(number, from: others + drawn) { drawn.append(number) }
        precondition(drawn.count == count, "the book is too small for this charter")
        pool.removeAll { drawn.contains($0) }
        return drawn
    }

    /// Fills a box round its specimens: first a near neighbor for each, so that the letter matters, and then others.
    private static func landfall(specimens: [Int], size: Int, known: [Int], rng: inout SeededRNG) -> Landfall {
        var box = specimens
        let others = rng.shuffled(Book.seaworthy.filter { !known.contains($0) && !specimens.contains($0) })
        for specimen in specimens where box.count < size {
            let near = others.filter { !box.contains($0) && isApart($0, from: box) }
                .map { (number: $0, distance: Book.point($0).distance(to: Book.point(specimen))) }
                .min { ($0.distance, $0.number) < ($1.distance, $1.number) }
            if let near { box.append(near.number) }
        }
        for number in others where box.count < size && !box.contains(number) && isApart(number, from: box) {
            box.append(number)
        }
        precondition(box.count == size, "the book is too small for this charter")
        return Landfall(specimens: specimens, box: rng.shuffled(box))
    }
}

/// How the Society receives the pair when they come home.
public enum Standing: Int, Codable, CaseIterable, Comparable, Sendable {
    case passenger, assistant, naturalist, fellow, medalist

    public init(score: Int, best: Int) {
        switch score * 100 / best {
        case ..<30: self = .passenger
        case ..<45: self = .assistant
        case ..<60: self = .naturalist
        case ..<75: self = .fellow
        default: self = .medalist
        }
    }

    public static func < (one: Standing, other: Standing) -> Bool { one.rawValue < other.rawValue }
}
