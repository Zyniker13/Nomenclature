import ColorBook
import Partners
import Voyage

/// The game's sentences. No player ever types to another: everything a partner reads is built here.
public enum Phrases {
    /// What to call a color on the card: "Prussian", or its whole name when two on the card share that word.
    public static func short(_ number: Int, among card: [Int]) -> String {
        let entry = Book.entry(number)
        let shared = card.contains { $0 != number && Book.entry($0).root == entry.root }
        return shared || entry.kind == nil ? entry.name : entry.root
    }

    public static func line(_ comparison: Comparison, card: [Int]) -> String {
        func the(_ number: Int) -> String { "the \(short(number, among: card))" }
        return switch comparison {
        case .lighter(let number): "lighter than \(the(number))"
        case .darker(let number): "darker than \(the(number))"
        case .bolder(let number): "bolder than \(the(number))"
        case .duller(let number): "duller than \(the(number))"
        case .nearer(let near, let far): "nearer \(the(near)) than \(the(far))"
        }
    }

    /// A stretch of a letter, so that the app can set each color beside its name.
    public enum Piece: Hashable, Sendable {
        case words(String)
        case color(Int, name: String)
    }

    /// The same sentence as `letter(_:card:)`, cut round its colors.
    public static func pieces(_ letter: Letter, card: [Int]) -> [Piece] {
        var pieces: [Piece] = []
        var rest = Substring(Self.letter(letter, card: card))
        for number in letter.comparisons.flatMap(\.references) {
            let name = short(number, among: card)
            guard let found = rest.firstRange(of: "the \(name)") else { continue }
            pieces.append(.words(String(rest[..<found.lowerBound]) + "the "))
            pieces.append(.color(number, name: name))
            rest = rest[found.upperBound...]
        }
        return pieces + [.words(String(rest))]
    }

    /// "It is darker than the Chestnut, duller than the Grass, and nearer the Grass than the Berlin."
    public static func letter(_ letter: Letter, card: [Int]) -> String {
        let lines = letter.comparisons.map { line($0, card: card) }
        return "It is \(list(lines))."
    }

    public static func list(_ parts: [String]) -> String {
        switch parts.count {
        case 0: ""
        case 1: parts[0]
        case 2: "\(parts[0]) and \(parts[1])"
        default: "\(parts.dropLast().joined(separator: ", ")), and \(parts[parts.count - 1])"
        }
    }

    /// "Is it like this? Neck of the mallard."
    public static func question(_ inquiry: Inquiry) -> String { "Is it like this? \(inquiry.example ?? "")." }

    public static func answer(_ likeness: Likeness) -> String {
        switch likeness {
        case .same: "The same"
        case .close: "Close"
        case .farOff: "Far off"
        }
    }

    public static func relation(_ relation: Relation) -> String {
        switch relation {
        case .lighter: "Lighter than"
        case .darker: "Darker than"
        case .bolder: "Bolder than"
        case .duller: "Duller than"
        case .nearer: "Nearer"
        }
    }

    public static func role(_ role: Role) -> String { role == .collector ? "Collector" : "Curator" }

    public static func standing(_ standing: Standing) -> String {
        switch standing {
        case .passenger: "Passenger"
        case .assistant: "Assistant"
        case .naturalist: "Naturalist"
        case .fellow: "Fellow of the Society"
        case .medalist: "Gold Medalist"
        }
    }

    public static func reception(_ standing: Standing) -> String {
        switch standing {
        case .passenger: "The Society thanks you for the postcards."
        case .assistant: "The Society has found shelf space for your plates."
        case .naturalist: "The Society has bound your plates."
        case .fellow: "The Society has elected you both."
        case .medalist: "The Society has struck you both a medal."
        }
    }

    public static func specimen(_ index: Int) -> String { "Specimen \(["A", "B", "C"][index])" }

    public static func stop(_ stop: Int) -> String {
        let ordinals = ["First", "Second", "Third", "Fourth", "Fifth"]
        return "\(ordinals[min(stop, ordinals.count - 1)]) Landfall"
    }

    public static func kingdom(_ kingdom: Kingdom) -> String { kingdom.rawValue.capitalized }

    public static func skill(_ skill: Skill) -> String {
        switch skill {
        case .apprentice: "Apprentice"
        case .able: "Able"
        case .seasoned: "Seasoned"
        }
    }

    /// What the button that hands the work over says.
    public static func commit(_ sailing: Sailing) -> String {
        switch sailing.voyage.phase {
        case .writing: "Send Letters"
        case .asking:
            switch sailing.draft.inquiries.count(where: { $0 != nil }) {
            case 0: "Ask Nothing"
            case 1: "Post Question"
            default: "Post Questions"
            }
        case .answering: sailing.voyage.landfall.inquiries.count(where: { $0 != nil }) == 1 ? "Send Answer" : "Send Answers"
        case .printing: "Print Plates"
        case .unveiled: sailing.voyage.stop + 1 < sailing.voyage.landfalls.count ? "Sail On" : "Sail Home"
        case .home: "Done"
        }
    }

    /// What the player at this desk should do now.
    public static func instruction(_ sailing: Sailing) -> String {
        if sailing.voyage.turn == nil { return "" }
        guard sailing.isPlayersTurn else {
            let work = sailing.voyage.turn == .collector ? "Your Collector is writing." : "Your Curator is at work."
            if case .far = sailing.company { return "\(work) You can put this away, and come back when it is your turn." }
            return work
        }
        switch sailing.voyage.phase {
        case .writing: return "Compare each specimen with colors on the card."
        case .asking: return "Choose an example in the book to ask about it, or ask nothing."
        case .answering: return "Is the specimen like the example? Answer by eye."
        case .printing: return "Choose a paint and a name for each specimen."
        case .unveiled, .home: return ""
        }
    }

    public static func mark(_ mark: PlateMark) -> String {
        switch (mark.paintRight, mark.nameRight) {
        case (true, true): "Paint and name are right."
        case (true, false): "The paint is right."
        case (false, true): "The name is right."
        case (false, false): "Neither is right."
        }
    }

    /// What kind of game a journal entry was, and who it was with.
    public static func kept(_ entry: JournalEntry) -> String {
        if entry.kind == .packet { return "daily packet" }
        return switch entry.company {
        case .bot(let role, let skill): "as \(Phrases.role(role)) with \(skill == .able ? "an" : "a") \(skill.rawValue) partner"
        case .sameRoom: "two at one device"
        case .far: "with a partner far away"
        case .guide: "first lesson"
        }
    }

    /// How a far voyage stands, for the list at home.
    public static func state(_ row: Correspondence.Row) -> String {
        switch row.state {
        case .yours: "You are the \(role(row.seat)). It is your turn."
        case .waiting:
            row.partner == nil ? "Waiting for a partner to join." : "Waiting for your \(role(row.seat.partner))."
        case .unsent: "Your last move hasn’t been sent. It goes when Game Center answers."
        case .partnerLeft: "Your partner has left this voyage."
        case .tooNew: "Your partner has a newer version. Update the game to go on."
        case .unreadable: "This voyage can’t be read."
        }
    }

    public static func points(_ points: Int) -> String { points == 1 ? "1 point" : "\(points) points" }

    public static func problem(_ problem: DeskProblem, card: [Int]) -> String {
        switch problem {
        case .notNow: "You can't do that yet."
        case .letterFull: "A letter holds three lines. Take one out first."
        case .alreadySaid: "Your letter already says that."
        case .sameReference: "Choose a different color to compare it with."
        case .notSo(let comparison): "That isn't so. It is not \(line(comparison, card: card))."
        case .tooClose(let comparison): "Too close to call: \(line(comparison, card: card))."
        case .noStamps: "You have no stamps left."
        case .unfinished: "Finish all three specimens first."
        case .guide(let wish): wish
        }
    }
}
