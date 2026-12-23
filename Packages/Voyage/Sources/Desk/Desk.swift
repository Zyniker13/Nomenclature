import ColorBook
import Voyage

/// The five ways to begin a line of a letter.
public enum Relation: String, Codable, CaseIterable, Sendable {
    case lighter, darker, bolder, duller, nearer

    public var references: Int { self == .nearer ? 2 : 1 }

    func comparison(_ numbers: [Int]) -> Comparison {
        switch self {
        case .lighter: .lighter(than: numbers[0])
        case .darker: .darker(than: numbers[0])
        case .bolder: .bolder(than: numbers[0])
        case .duller: .duller(than: numbers[0])
        case .nearer: .nearer(to: numbers[0], than: numbers[1])
        }
    }
}

/// One thing a player does at the desk. Only `commit` and `sailOn` reach the partner.
public enum Deed: Codable, Hashable, Sendable {
    case look(at: Int)
    /// Begins a line. Choosing the same relation again puts the pen down.
    case relation(Relation)
    /// Names a color from the card, which finishes the line once it has enough.
    case reference(Int)
    case removeLine(Int)
    /// Asks about an example for the specimen in view. Asking the same thing again takes it back.
    case ask(Inquiry)
    case answer(Likeness)
    case paint(Int)
    case name(Int)
    /// Crosses a paint out for the specimen in view, or brings it back. It is only a note.
    case crossOut(Int)
    case commit
    case sailOn
}

public enum DeskProblem: Error, Hashable, Sendable {
    case notNow
    case letterFull
    case alreadySaid
    case sameReference
    case notSo(Comparison)
    case tooClose(Comparison)
    case noStamps
    case unfinished
    /// The guide wants something else first.
    case guide(String)
}

/// A player's unsent work on the current landfall.
public struct Draft: Codable, Hashable, Sendable {
    public internal(set) var inView = 0
    public internal(set) var relation: Relation?
    public internal(set) var references: [Int] = []
    public internal(set) var lines: [[Comparison]] = Draft.blank([])
    public internal(set) var inquiries: [Inquiry?] = Draft.blank(nil)
    public internal(set) var answers: [Likeness?] = Draft.blank(nil)
    public internal(set) var paints: [Int?] = Draft.blank(nil)
    public internal(set) var names: [Int?] = Draft.blank(nil)
    public internal(set) var crossedOut: [Set<Int>] = Draft.blank([])

    public init() {}

    private static func blank<Value>(_ value: Value) -> [Value] { Array(repeating: value, count: Charter.specimens) }

    /// Does one deed, or throws and changes nothing. `commit` is left to `Sailing`, which has the voyage.
    mutating func perform(_ deed: Deed, in voyage: Voyage, as seat: Role) throws(DeskProblem) {
        if case .look(let index) = deed {
            guard (0..<Charter.specimens).contains(index) else { throw .notNow }
            inView = index
            relation = nil
            references = []
            return
        }
        guard voyage.turn == seat else { throw .notNow }
        switch deed {
        case .relation, .reference, .removeLine:
            guard voyage.phase == .writing else { throw .notNow }
            try write(deed, in: voyage)
        case .ask(let inquiry):
            guard voyage.phase == .asking, voyage.landfall.box.contains(inquiry.number), inquiry.example != nil else {
                throw .notNow
            }
            if inquiries[inView] == inquiry {
                inquiries[inView] = nil
            } else {
                let others = inquiries.enumerated().count { $0.offset != inView && $0.element != nil }
                guard others < voyage.stamps else { throw .noStamps }
                inquiries[inView] = inquiry
            }
        case .answer(let likeness):
            guard voyage.phase == .answering, voyage.landfall.inquiries[inView] != nil else { throw .notNow }
            answers[inView] = likeness
        case .paint(let number): try choose(number, for: \.paints, in: voyage)
        case .name(let number): try choose(number, for: \.names, in: voyage)
        case .crossOut(let number):
            guard voyage.landfall.box.contains(number) else { throw .notNow }
            if crossedOut[inView].remove(number) == nil { crossedOut[inView].insert(number) }
        case .look, .commit, .sailOn: throw .notNow
        }
    }

    private mutating func write(_ deed: Deed, in voyage: Voyage) throws(DeskProblem) {
        switch deed {
        case .relation(let chosen):
            guard lines[inView].count < Letter.limit else { throw .letterFull }
            relation = relation == chosen ? nil : chosen
            references = []
        case .reference(let number):
            guard let relation, voyage.card.contains(number) else { throw .notNow }
            guard !references.contains(number) else { throw .sameReference }
            guard references.count + 1 == relation.references else {
                references.append(number)
                return
            }
            let comparison = relation.comparison(references + [number])
            guard !lines[inView].contains(comparison) else { throw .alreadySaid }
            switch comparison.verdict(for: Book.point(voyage.landfall.specimens[inView])) {
            case .so: break
            case .tooClose: throw .tooClose(comparison)
            case .notSo: throw .notSo(comparison)
            }
            lines[inView].append(comparison)
            self.relation = nil
            references = []
        case .removeLine(let index):
            guard lines[inView].indices.contains(index) else { throw .notNow }
            lines[inView].remove(at: index)
        default: throw .notNow
        }
    }

    /// Chooses a paint or a name for the specimen in view. A choice made elsewhere moves here, and choosing it again
    /// puts it back.
    private mutating func choose(
        _ number: Int, for choices: WritableKeyPath<Draft, [Int?]>, in voyage: Voyage
    ) throws(DeskProblem) {
        guard voyage.phase == .printing || voyage.phase == .asking, voyage.landfall.box.contains(number) else { throw .notNow }
        let before = self[keyPath: choices][inView]
        for index in 0..<Charter.specimens where self[keyPath: choices][index] == number { self[keyPath: choices][index] = nil }
        self[keyPath: choices][inView] = before == number ? nil : number
    }

    /// The finished work, or nil when something is still missing.
    func move(in phase: Voyage.Phase, landfall: Landfall) -> Move? {
        switch phase {
        case .writing: return lines.allSatisfy { !$0.isEmpty } ? .send(lines.map(Letter.init)) : nil
        case .asking: return .ask(inquiries)
        case .answering:
            let complete = zip(landfall.inquiries, answers).allSatisfy { $0 == nil || $1 != nil }
            return complete ? .answer(zip(landfall.inquiries, answers).map { $0 == nil ? nil : $1 }) : nil
        case .printing:
            let plates = zip(paints, names).compactMap { paint, name in
                if let paint, let name { Plate(paint: paint, name: name) } else { nil }
            }
            return plates.count == Charter.specimens ? .print(plates) : nil
        case .unveiled, .home: return nil
        }
    }
}
