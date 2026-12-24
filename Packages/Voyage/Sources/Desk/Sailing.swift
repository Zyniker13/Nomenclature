import Partners
import Voyage

/// Who sits at the other desk.
public enum Company: Codable, Hashable, Sendable {
    /// A bot. The player keeps one seat for the whole voyage.
    case bot(playerSits: Role, Skill)
    /// Someone in the same room. The device is handed over whenever the turn passes.
    case sameRoom
    /// Someone far away, whose moves arrive from outside.
    case far(playerSits: Role)
    /// The guide: Curator at the first stop and Collector at the second.
    case guide
}

/// One game in progress, as this device sees it. The app draws it and passes deeds to it, and holds no rules itself.
public struct Sailing: Codable, Hashable, Sendable {
    public private(set) var voyage: Voyage
    public let company: Company
    public private(set) var draft = Draft()
    public private(set) var guide: Guide?
    /// Who holds the device, when two people share it.
    private var holder = Role.collector
    /// True while the device is being passed, so that neither desk shows.
    public private(set) var isBeingPassed: Bool

    public init(voyage: Voyage, company: Company) {
        self.voyage = voyage
        self.company = company
        isBeingPassed = company == .sameRoom
    }

    /// The short first game that teaches both seats.
    public static func guided() -> Sailing {
        var sailing = Sailing(voyage: Guide.voyage(), company: .guide)
        sailing.guide = Guide()
        return sailing
    }

    /// The seat this device shows.
    public var seat: Role {
        switch company {
        case .bot(let role, _), .far(let role): role
        case .sameRoom: holder
        case .guide: voyage.stop == 0 ? .curator : .collector
        }
    }

    public var isPlayersTurn: Bool { voyage.turn == seat && !isBeingPassed }
    /// True when the move belongs to a bot, so the app should call `letPartnerMove()`.
    public var isBotsTurn: Bool {
        guard let turn = voyage.turn, turn != seat else { return false }
        switch company {
        case .bot, .guide: return true
        case .sameRoom, .far: return false
        }
    }

    public var canCommit: Bool { isPlayersTurn && draft.move(in: voyage.phase, landfall: voyage.landfall) != nil }

    /// Does one deed, or throws the reason it can't be done and changes nothing.
    public mutating func perform(_ deed: Deed) throws(DeskProblem) {
        guard !isBeingPassed else { throw .notNow }
        if let guide, !guide.permits(deed) { throw .guide(guide.step.wish) }
        switch deed {
        case .commit:
            guard isPlayersTurn else { throw .notNow }
            guard let move = draft.move(in: voyage.phase, landfall: voyage.landfall) else { throw .unfinished }
            try make(move)
        case .sailOn: try make(.sailOn)
        default:
            var changed = draft
            try changed.perform(deed, in: voyage, as: seat)
            draft = changed
        }
        guide?.did(deed)
    }

    private mutating func make(_ move: Move) throws(DeskProblem) {
        do { try voyage.make(move) } catch { throw .notNow }
        if move == .sailOn { draft = Draft() }
        draft.inView = firstUnfinished
        settleSeats()
    }

    /// Answers go only where there was a question, so look there first.
    private var firstUnfinished: Int {
        voyage.phase == .answering ? voyage.landfall.inquiries.firstIndex { $0 != nil } ?? 0 : 0
    }

    private mutating func settleSeats() {
        guard company == .sameRoom, let turn = voyage.turn, turn != holder else { return }
        holder = turn
        isBeingPassed = true
    }

    /// The other person has the device now.
    public mutating func takeOver() { isBeingPassed = false }

    /// Lets the bot make its one move. Does nothing when it isn't the bot's turn.
    public mutating func letPartnerMove() {
        guard isBotsTurn, let turn = voyage.turn else { return }
        let move: Move? =
            switch company {
            case .bot(_, let skill): Partner.move(in: voyage, as: turn, skill: skill)
            case .guide: Guide.partnerMove(in: voyage)
            case .sameRoom, .far: nil
            }
        guard let move else { return }
        try? make(move)
    }

    /// Takes the state a far partner sent.
    public mutating func receive(_ sent: Voyage) {
        guard case .far = company, sent.seed == voyage.seed, sent != voyage else { return }
        if sent.stop != voyage.stop { draft = Draft() }
        voyage = sent
        draft.inView = firstUnfinished
    }

    /// The guide's Continue button.
    public mutating func continueGuide() { guide?.advance() }

    /// What a Collector who knew every example would answer, for the assist.
    public func honestAnswer(for index: Int) -> Likeness? {
        voyage.landfall.inquiries.indices.contains(index)
            ? voyage.landfall.inquiries[index].map { Likeness.honest(for: voyage.landfall.specimens[index], about: $0) } : nil
    }
}
