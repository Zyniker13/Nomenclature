import ColorBook
import Foundation
import Partners
import Voyage

/// One finished game, kept with its plates.
public struct JournalEntry: Codable, Hashable, Identifiable, Sendable {
    public struct Print: Codable, Hashable, Sendable {
        public let specimen: Int
        public let plate: Plate
        public var mark: PlateMark { PlateMark(paintRight: plate.paint == specimen, nameRight: plate.name == specimen) }
    }
    public let id: String
    public let day: Day
    public let seed: UInt64
    public let kind: Charter.Kind
    public let company: Company
    public let score: Int
    public let best: Int
    public let prints: [Print]

    public var standing: Standing { Standing(score: score, best: best) }

    public init(_ sailing: Sailing, on day: Day) {
        let voyage = sailing.voyage
        id = "\(day.text)-\(voyage.seed)-\(voyage.score)"
        self.day = day
        seed = voyage.seed
        kind = voyage.charter.kind
        company = sailing.company
        score = voyage.score
        best = voyage.charter.bestScore
        prints = voyage.landfalls.flatMap { landfall in
            zip(landfall.specimens, landfall.plates).map { Print(specimen: $0, plate: $1) }
        }
    }
}

/// A calendar day, the same words everywhere: "2026-12-23".
public struct Day: Codable, Hashable, Comparable, Sendable {
    public let text: String

    public init(year: Int, month: Int, day: Int) {
        func padded(_ value: Int, _ width: Int) -> String {
            let digits = String(value)
            return String(repeating: "0", count: max(0, width - digits.count)) + digits
        }
        text = "\(padded(year, 4))-\(padded(month, 2))-\(padded(day, 2))"
    }

    /// The day in the player's own time zone, on the calendar everyone shares.
    public init(_ date: Date, in zone: TimeZone = .current) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        self.init(year: parts.year ?? 0, month: parts.month ?? 0, day: parts.day ?? 0)
    }

    /// Everyone's daily packet has the same colors: this seed comes from the date alone.
    public var packetSeed: UInt64 {
        // FNV-1a, spread by SplitMix64.
        let hash = text.utf8.reduce(0xCBF2_9CE4_8422_2325 as UInt64) { ($0 ^ UInt64($1)) &* 0x100_0000_01B3 }
        return SplitMix64.derive(from: hash)
    }

    public static func < (one: Day, other: Day) -> Bool { one.text < other.text }
}

public struct Preferences: Codable, Hashable, Sendable {
    public var skill = Skill.able
    /// Dims the paints that a letter rules out.
    public var marksRuledOutPaints = false
    /// Writes each color in words beneath it.
    public var describesColors = false
    public var sound = true
    public var haptics = true

    public init() {}

    /// A file from an older version may lack a setting; it takes the default.
    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        skill = try values.decodeIfPresent(Skill.self, forKey: .skill) ?? skill
        marksRuledOutPaints = try values.decodeIfPresent(Bool.self, forKey: .marksRuledOutPaints) ?? marksRuledOutPaints
        describesColors = try values.decodeIfPresent(Bool.self, forKey: .describesColors) ?? describesColors
        sound = try values.decodeIfPresent(Bool.self, forKey: .sound) ?? sound
        haptics = try values.decodeIfPresent(Bool.self, forKey: .haptics) ?? haptics
    }
}

/// Everything the game keeps between launches.
public struct Logbook: Codable, Hashable, Sendable {
    public var preferences = Preferences()
    public var hasFinishedGuide = false
    /// Colors the player has seen settled, which are inked in their copy of the book.
    public private(set) var inked: Set<Int> = Set(Charter.firstCard)
    /// Finished games, newest first.
    public private(set) var journal: [JournalEntry] = []
    /// The voyage in progress, if there is one.
    public private(set) var current: Sailing?
    /// The daily packet in progress. It has a place of its own, so that starting a voyage can't buy a second try.
    public private(set) var openPacket: Sailing?
    /// Voyages with partners far away, by match. The post office has them too; this copy holds the drafts, and what is unsent.
    public internal(set) var far: [String: FarVoyage] = [:]

    public init() {}

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        preferences = try values.decodeIfPresent(Preferences.self, forKey: .preferences) ?? preferences
        hasFinishedGuide = try values.decodeIfPresent(Bool.self, forKey: .hasFinishedGuide) ?? hasFinishedGuide
        inked = try values.decodeIfPresent(Set<Int>.self, forKey: .inked) ?? inked
        journal = try values.decodeIfPresent([JournalEntry].self, forKey: .journal) ?? journal
        // A game saved by rules this version can't read is let go; the rest of the logbook is kept.
        current = try? values.decodeIfPresent(Sailing.self, forKey: .current)
        openPacket = try? values.decodeIfPresent(Sailing.self, forKey: .openPacket)
        far = (try? values.decodeIfPresent([String: FarVoyage].self, forKey: .far)) ?? far
    }

    /// Colors that can be inked by playing. The rest are shown from the start.
    public static let toCollect = Book.seaworthy.count

    /// How many of those are inked.
    public var inkedAtSea: Int { inked.subtracting(Book.ashore).count }

    public func isInked(_ number: Int) -> Bool { inked.contains(number) || Book.ashore.contains(number) }

    /// Keeps the state of a game after each change. A finished one goes into the journal. The guide is never kept.
    public mutating func keep(_ sailing: Sailing, on day: Day) {
        guard sailing.company != .guide else { return }
        inked.formUnion(sailing.voyage.card)
        let isHome = sailing.voyage.phase == .home
        if case .far = sailing.company {
            // `far` keeps it, with the moves that made it.
        } else if sailing.voyage.charter.kind == .packet {
            openPacket = isHome ? nil : sailing
        } else {
            current = isHome ? nil : sailing
        }
        guard isHome else { return }
        let entry = JournalEntry(sailing, on: day)
        if !journal.contains(where: { $0.id == entry.id }) { journal.insert(entry, at: 0) }
    }

    /// The result of a day's packet, whichever day it was finished. Only the first try is kept.
    public func packet(on day: Day) -> JournalEntry? {
        journal.last { $0.kind == .packet && $0.seed == day.packetSeed }
    }

    /// The day's packet, if it has been opened and not finished.
    public func openPacket(on day: Day) -> Sailing? { openPacket?.voyage.seed == day.packetSeed ? openPacket : nil }

    /// Whether this is someone who has never played, who must be shown how.
    public var needsGuide: Bool { !hasFinishedGuide && journal.isEmpty && current == nil && openPacket == nil }

    public func best(_ kind: Charter.Kind) -> Int? { journal.filter { $0.kind == kind }.map(\.score).max() }
}

/// Reads and writes the logbook as one JSON file.
public struct LogbookFile: Sendable {
    public let url: URL
    public init(url: URL) { self.url = url }

    /// The saved logbook, or a new one. A file that can't be read is set aside, never overwritten.
    public func read() -> Logbook {
        guard let data = try? Data(contentsOf: url) else { return Logbook() }
        if let logbook = try? JSONDecoder().decode(Logbook.self, from: data) { return logbook }
        let aside = url.appendingPathExtension("unreadable")
        try? FileManager.default.removeItem(at: aside)
        try? FileManager.default.moveItem(at: url, to: aside)
        return Logbook()
    }

    public func write(_ logbook: Logbook) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(logbook).write(to: url, options: .atomic)
    }
}
