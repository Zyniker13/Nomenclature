import Foundation
import Voyage

/// What travels between two devices: the seed, and every move since. The one who opens it plays the moves again by the
/// rules, so a parcel can't say anything that the rules don't allow.
public struct Parcel: Codable, Hashable, Sendable {
    /// Goes up when the deal or the rules change, so that an older app doesn't misread a newer game.
    public static let version = 1

    public let version: Int
    public let seed: UInt64
    public let moves: [Move]

    public init(seed: UInt64, moves: [Move], version: Int = Parcel.version) {
        self.version = version
        self.seed = seed
        self.moves = moves
    }

    public enum Problem: Error, Hashable, Sendable {
        /// The partner's app is newer than this one.
        case tooNew
        case unreadable
    }

    private struct Label: Decodable { let version: Int }

    public init(data: Data) throws(Problem) {
        // The version is read by itself first, because a newer parcel may hold moves this app has never heard of.
        guard let label = try? JSONDecoder().decode(Label.self, from: data) else { throw .unreadable }
        guard label.version <= Self.version else { throw .tooNew }
        guard let parcel = try? JSONDecoder().decode(Parcel.self, from: data) else { throw .unreadable }
        self = parcel
    }

    public func data() throws -> Data { try JSONEncoder().encode(self) }

    /// The voyage after so many of the moves.
    func voyage(after count: Int) throws(Problem) -> Voyage {
        var voyage = Voyage(seed: seed)
        for move in moves.prefix(count) {
            do { try voyage.make(move) } catch { throw .unreadable }
        }
        return voyage
    }
}

/// A voyage with someone far away. It keeps every move that is known here, and shows the player the voyage up to the first
/// unveiling they haven't left: a partner who has gone ahead never hides the true colors from them.
public struct FarVoyage: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public private(set) var parcel: Parcel
    public private(set) var sailing: Sailing
    /// How many of the moves the player has been shown.
    private var shown = 0

    public var seat: Role { sailing.seat }

    /// A new voyage. Whoever begins it is the Collector, who writes first.
    public init(id: String, seed: UInt64) {
        self.id = id
        parcel = Parcel(seed: seed, moves: [])
        sailing = Sailing(voyage: Voyage(seed: seed), company: .far(playerSits: .collector))
    }

    /// A voyage this device hasn't seen before. It opens where the player last did something.
    public init(id: String, seat: Role, parcel: Parcel) throws(Parcel.Problem) {
        self.id = id
        self.parcel = parcel
        sailing = Sailing(voyage: Voyage(seed: parcel.seed), company: .far(playerSits: seat))
        shown = try Self.ownMoves(in: parcel, by: seat)
        try show(parcel, from: shown)
    }

    /// The number of moves up to the player's last one.
    private static func ownMoves(in parcel: Parcel, by seat: Role) throws(Parcel.Problem) -> Int {
        var voyage = Voyage(seed: parcel.seed)
        var last = 0
        for (index, move) in parcel.moves.enumerated() {
            if voyage.turn == seat { last = index + 1 }
            do { try voyage.make(move) } catch { throw .unreadable }
        }
        return last
    }

    /// Does one deed, or throws the reason it can't be done and changes nothing.
    public mutating func perform(_ deed: Deed) throws(DeskProblem) {
        let move = deed == .commit ? sailing.draft.move(in: sailing.voyage.phase, landfall: sailing.voyage.landfall) : nil
        try sailing.perform(deed)
        if let move { note(move) }
        guard deed == .sailOn else { return }
        if shown == parcel.moves.count {
            note(.sailOn)
        } else {
            // The partner has sailed on already, and this catches up with them.
            shown += 1
            try? show(parcel, from: shown)
        }
    }

    private mutating func note(_ move: Move) {
        parcel = Parcel(seed: parcel.seed, moves: parcel.moves + [move])
        shown += 1
    }

    /// Takes in what came from outside. The longer story wins, and where the two disagree, the one from outside does: the
    /// player has another device, and played on that.
    public mutating func receive(_ sent: Parcel) throws(Parcel.Problem) {
        guard sent != parcel, !isAhead(of: sent) else { return }
        guard sent.seed == parcel.seed, sent.moves.starts(with: parcel.moves) else {
            self = try FarVoyage(id: id, seat: seat, parcel: sent)
            return
        }
        try show(sent, from: shown)
    }

    /// Shows moves until there are no more, or until true colors that the player should see.
    private mutating func show(_ sent: Parcel, from start: Int) throws(Parcel.Problem) {
        // The whole parcel has to be sound, and not only the part that is shown now.
        _ = try sent.voyage(after: sent.moves.count)
        var count = start
        var voyage = try sent.voyage(after: count)
        while count < sent.moves.count, voyage.phase != .unveiled {
            count += 1
            voyage = try sent.voyage(after: count)
        }
        parcel = sent
        shown = count
        sailing.receive(voyage)
    }

    private func isAhead(of sent: Parcel) -> Bool {
        sent.seed == parcel.seed && parcel.moves.count > sent.moves.count && parcel.moves.starts(with: sent.moves)
    }

    /// Whether the partner should be sent this, given what they have. Sailing on is each player's own affair, and goes with
    /// the next letter.
    public func isOwed(over sent: Parcel?) -> Bool {
        let known = sent?.moves.count ?? 0
        if let sent, !isAhead(of: sent) { return false }
        guard parcel.moves.dropFirst(known).contains(where: { $0 != .sailOn }) else { return false }
        return (try? parcel.voyage(after: parcel.moves.count))?.turn != seat
    }

    /// Whether the last plates are printed, so that nothing more need be sent.
    public var isComplete: Bool {
        guard let voyage = try? parcel.voyage(after: parcel.moves.count) else { return false }
        return voyage.phase == .home || voyage.phase == .unveiled && voyage.stop + 1 == voyage.landfalls.count
    }

    /// Whether the player has seen it to its end.
    public var isHome: Bool { sailing.voyage.phase == .home }

    /// Whether there is something here for the player to do or to see.
    public var wantsPlayer: Bool {
        if isHome { return false }
        if sailing.isPlayersTurn { return true }
        // At an unveiling the Collector goes on to the next letters, and either of them may close the last one.
        return sailing.voyage.phase == .unveiled && (seat == .collector || isComplete || shown < parcel.moves.count)
    }
}
