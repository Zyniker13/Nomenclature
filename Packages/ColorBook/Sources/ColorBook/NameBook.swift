import Foundation

/// What a color's name is named after.
public enum NameKind: String, Codable, CaseIterable, Sendable {
    case plant, animal, mineral, chemist, place, person, food, thing
}

/// The broad color a name's color word belongs to: "Buff" and "Ocher" are both `buff`.
public enum ColorFamily: String, Codable, CaseIterable, Sendable {
    case red, orange, yellow, green, blue, violet, purple, pink, brown, buff, olive, drab, gray, black, white
}

/// Things that show a color, in the manner of Werner's 1821 book.
public struct NameExamples: Codable, Hashable, Sendable {
    public var animal: String?
    public var vegetable: String?
    public var mineral: String?

    public init(animal: String? = nil, vegetable: String? = nil, mineral: String? = nil) {
        self.animal = animal
        self.vegetable = vegetable
        self.mineral = mineral
    }
}

/// One named color.
public struct NamedColor: Codable, Hashable, Identifiable, Sendable {
    /// Unique within its book and stable between versions, such as `prussian-blue`.
    public let id: String
    /// The name as the book prints it: "Prussian Blue".
    public let name: String
    /// The name without its color word: "Prussian".
    public let root: String
    /// The word the root leaves out: "Blue". Nil when the name has none, as in "Magenta".
    public let colorWord: String?
    public let family: ColorFamily?
    /// What the root is named after. Nil when it is not something a player could picture.
    public let kind: NameKind?
    public let srgb: SRGB
    public let point: ColorPoint
    /// The number the book gives this color, if it numbers them.
    public let number: Int?
    public let examples: NameExamples?
    public let note: String?

    public init(
        id: String, name: String, root: String, colorWord: String? = nil, family: ColorFamily? = nil,
        kind: NameKind? = nil, srgb: SRGB, point: ColorPoint? = nil, number: Int? = nil,
        examples: NameExamples? = nil, note: String? = nil
    ) {
        self.id = id
        self.name = name
        self.root = root
        self.colorWord = colorWord
        self.family = family
        self.kind = kind
        self.srgb = srgb
        self.point = point ?? srgb.point
        self.number = number
        self.examples = examples
        self.note = note
    }
}

/// The terms on which a book's names may be shown.
public struct BookTerms: Codable, Hashable, Sendable {
    public enum Status: String, Codable, Sendable {
        case publicDomain
        case open
        /// Shown only with the owner's written permission. A game must refuse the book without it.
        case licensed
    }

    public let status: Status
    /// Shown wherever the game credits its names.
    public let notice: String
    /// A mark that must come before every name, such as a trademark. `displayName(of:)` adds it.
    public let namePrefix: String?

    public init(status: Status, notice: String, namePrefix: String? = nil) {
        self.status = status
        self.notice = notice
        self.namePrefix = namePrefix
    }
}

/// A list of named colors that a game can play with.
public struct NameBook: Codable, Hashable, Identifiable, Sendable {
    public static let currentFormat = 1

    public let format: Int
    public let id: String
    public let title: String
    public let author: String?
    public let year: Int?
    public let source: String
    public let terms: BookTerms
    public let entries: [NamedColor]

    public init(
        id: String, title: String, author: String? = nil, year: Int? = nil, source: String, terms: BookTerms,
        entries: [NamedColor]
    ) {
        self.format = Self.currentFormat
        self.id = id
        self.title = title
        self.author = author
        self.year = year
        self.source = source
        self.terms = terms
        self.entries = entries
    }

    /// Reads and checks a book. It throws rather than return a book with a problem.
    public init(json: Data) throws {
        let book = try JSONDecoder().decode(NameBook.self, from: json)
        let problems = book.problems()
        guard problems.isEmpty else { throw NameBookError.invalid(problems) }
        self = book
    }

    /// Entries whose names point to something a player can picture.
    public var picturable: [NamedColor] { entries.filter { $0.kind != nil } }

    public func entry(id: String) -> NamedColor? { entries.first { $0.id == id } }

    /// The name as it must be shown, with the owner's mark when the terms ask for one.
    public func displayName(of entry: NamedColor) -> String { prefixed(entry.name) }

    /// The name without its color word, with the owner's mark when the terms ask for one.
    public func displayRoot(of entry: NamedColor) -> String { prefixed(entry.root) }

    private func prefixed(_ text: String) -> String { terms.namePrefix.map { "\($0) \(text)" } ?? text }

    /// Everything wrong with the book, in words. An empty list means it is ready to use.
    public func problems() -> [String] {
        var found: [String] = []
        if format != Self.currentFormat { found.append("format \(format) is not \(Self.currentFormat)") }
        if id.isEmpty || title.isEmpty || source.isEmpty || terms.notice.isEmpty {
            found.append("the id, title, source, and notice must all be filled in")
        }
        if entries.isEmpty { found.append("the book has no colors") }
        var ids: Set<String> = []
        for entry in entries {
            if !ids.insert(entry.id).inserted { found.append("\(entry.id): the id is used twice") }
            if entry.id.isEmpty || entry.name.isEmpty || entry.root.isEmpty {
                found.append("\(entry.id): the id, name, and root must all be filled in")
            }
            if !entry.name.hasPrefix(entry.root) { found.append("\(entry.id): the name does not start with its root") }
            if !Self.matches(entry.point, entry.srgb.point) {
                found.append("\(entry.id): the point does not match \(entry.srgb.hex)")
            }
        }
        return found
    }

    /// Whether a stored point is the color's own, allowing for the last digit of rounding.
    private static func matches(_ stored: ColorPoint, _ computed: ColorPoint) -> Bool {
        let near = [
            stored.lightness - computed.lightness, stored.a - computed.a, stored.b - computed.b,
            stored.chroma - computed.chroma,
        ].allSatisfy { abs($0) <= 2 }
        // One step of rounding moves the hue of a near-gray a long way and that of a bold color very little.
        let hueSlack = 5 + 12_000 / max(stored.chroma, 1)
        return near && (stored.chroma < 20 || abs(stored.hueDifference(from: computed)) <= hueSlack)
    }
}

public enum NameBookError: Error, Equatable {
    case invalid([String])
}

extension NameBook {
    /// Robert Ridgway's "Color Standards and Color Nomenclature" (1912): 1,117 colors measured from a scan
    /// of the printed plates. Use `picturable` for names a player can reason about.
    public static let ridgway1912: NameBook = {
        guard let url = Bundle.module.url(forResource: "ridgway-1912", withExtension: "json"),
            let data = try? Data(contentsOf: url), let book = try? NameBook(json: data)
        else { preconditionFailure("ColorBook was built without a sound ridgway-1912.json") }
        return book
    }()
}
