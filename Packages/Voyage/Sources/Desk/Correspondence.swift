import Foundation
import Observation
import Voyage

/// Someone who can be asked to play.
public struct Friend: Hashable, Identifiable, Sendable {
    public let id: String
    public let name: String
    public init(id: String, name: String) {
        self.id = id
        self.name = name
    }
}

/// One match as the service that carries it sees it.
public struct PostedMatch: Hashable, Identifiable, Sendable {
    public let id: String
    public var seat: Role
    /// The name the service shows for the partner, once there is one.
    public var partner: String?
    public var isPlayersTurn: Bool
    public var isOver: Bool
    public var partnerHasLeft: Bool
    /// The last parcel sent, or nothing before the first.
    public var data: Data

    public init(
        id: String, seat: Role, partner: String?, isPlayersTurn: Bool, isOver: Bool = false, partnerHasLeft: Bool = false,
        data: Data = Data()
    ) {
        self.id = id
        self.seat = seat
        self.partner = partner
        self.isPlayersTurn = isPlayersTurn
        self.isOver = isOver
        self.partnerHasLeft = partnerHasLeft
        self.data = data
    }
}

/// What carries parcels between two players: Game Center in the app, and a table top in the tests.
@MainActor
public protocol PostOffice: AnyObject {
    /// Whether the player is signed in.
    var isOpen: Bool { get }
    func friends() async -> [Friend]
    func matches() async throws -> [PostedMatch]
    /// Begins a match with a friend, or with anyone when nil. That may turn out to be a match someone else began.
    func begin(with friend: Friend?) async throws -> PostedMatch
    /// Sends a parcel and hands the turn to the partner.
    func pass(_ id: String, data: Data) async throws
    /// Sends the last parcel and ends the match.
    func finish(_ id: String, data: Data) async throws
    /// Gives a match up if it is still going, and forgets it.
    func leave(_ id: String) async throws
}

/// Keeps the player's far voyages in step with the post office. What a player does is kept on the device first and sent
/// after, so that nothing is lost when there is no connection.
@MainActor
@Observable
public final class Correspondence {
    /// How a voyage stands, for the list at home.
    public enum State: Hashable, Sendable {
        case yours, waiting
        /// Finished here, and not yet sent.
        case unsent
        case partnerLeft
        /// The partner has a newer version of the game.
        case tooNew
        case unreadable
    }

    public struct Row: Hashable, Identifiable, Sendable {
        public let id: String
        public let partner: String?
        public let seat: Role
        public let state: State
        /// Whether it can be opened. One whose partner has left may only be put away.
        public var canOpen: Bool { state == .yours || state == .waiting || state == .unsent }
    }

    public private(set) var isOpen = false
    public private(set) var friends: [Friend] = []
    /// True when the post office last gave no answer.
    public private(set) var isInTrouble = false
    /// True while a new voyage is being arranged.
    public private(set) var isBeginning = false

    private var matches: [PostedMatch] = []
    private var problems: [String: Parcel.Problem] = [:]
    @ObservationIgnored private let game: Game
    @ObservationIgnored private let office: any PostOffice
    @ObservationIgnored private var isWorking = false
    @ObservationIgnored private var hasMoreWork = false

    public init(game: Game, office: any PostOffice) {
        self.game = game
        self.office = office
        game.didWriteFar = { [weak self] in
            Task { await self?.refresh() }
        }
    }

    /// The voyages to show at home, with the ones that want the player first.
    public var rows: [Row] {
        let rows = matches.compactMap { match -> Row? in
            let far = game.logbook.far[match.id]
            if let far, far.isHome { return nil }
            return Row(id: match.id, partner: match.partner, seat: match.seat, state: state(of: match, far))
        }
        return rows.filter { $0.state == .yours } + rows.filter { $0.state != .yours }
    }

    /// Something about the far voyage on the table that the player should know, such as that their partner has left.
    public var trouble: String? {
        guard let row = rows.first(where: { $0.id == game.farID }), row.state != .yours, row.state != .waiting else { return nil }
        return Phrases.state(row)
    }

    private func state(of match: PostedMatch, _ far: FarVoyage?) -> State {
        switch problems[match.id] {
        case .tooNew: return .tooNew
        case .unreadable: return .unreadable
        case nil: break
        }
        guard let far else { return .waiting }
        if match.partnerHasLeft || match.isOver, !far.isComplete { return .partnerLeft }
        if match.isPlayersTurn, far.isOwed(over: try? Parcel(data: match.data)) {
            // While all is well it is on its way.
            return isInTrouble ? .unsent : .waiting
        }
        return far.wantsPlayer ? .yours : .waiting
    }

    /// Fetches what has come, sends what is owed, and clears away what is finished. Calls that come while it works are
    /// answered by one more round.
    public func refresh() async {
        hasMoreWork = true
        guard !isWorking else { return }
        isWorking = true
        while hasMoreWork {
            hasMoreWork = false
            await work()
        }
        isWorking = false
    }

    private func work() async {
        isOpen = office.isOpen
        guard isOpen else {
            matches = []
            return
        }
        do {
            matches = try await office.matches()
            isInTrouble = false
        } catch {
            isInTrouble = true
            return
        }
        for match in matches { take(match) }
        game.forgetFinished(except: Set(matches.map(\.id)))
        for match in matches { await settle(match) }
    }

    private func take(_ match: PostedMatch) {
        problems[match.id] = nil
        // Before the first letter there is no parcel, and only the one who began has anything to do.
        guard !match.data.isEmpty else {
            if match.isPlayersTurn, match.seat == .collector { game.beginFar(match.id) }
            return
        }
        do throws(Parcel.Problem) {
            try game.receiveFar(Parcel(data: match.data), for: match.id, as: match.seat)
        } catch { problems[match.id] = error }
    }

    private func settle(_ match: PostedMatch) async {
        guard problems[match.id] == nil, let far = game.logbook.far[match.id] else { return }
        do {
            if match.isOver {
                if far.isHome { try await office.leave(match.id) }
            } else if match.isPlayersTurn, !match.partnerHasLeft, far.isOwed(over: try? Parcel(data: match.data)) {
                let data = try far.parcel.data()
                if far.isComplete {
                    try await office.finish(match.id, data: data)
                } else {
                    try await office.pass(match.id, data: data)
                }
                guard let index = matches.firstIndex(where: { $0.id == match.id }) else { return }
                matches[index].data = data
                matches[index].isPlayersTurn = false
                matches[index].isOver = far.isComplete
                // The last plates may have been put away while they were on their way.
                if far.isComplete { hasMoreWork = true }
            }
        } catch { isInTrouble = true }
    }

    public func loadFriends() async { friends = await office.friends() }

    /// Begins a voyage and opens it. Returns false when that couldn't be done.
    @discardableResult
    public func begin(with friend: Friend?) async -> Bool {
        guard !isBeginning else { return false }
        isBeginning = true
        defer { isBeginning = false }
        do {
            let match = try await office.begin(with: friend)
            await refresh()
            if !matches.contains(where: { $0.id == match.id }) { matches.append(match) }
            take(match)
            open(match.id)
            return true
        } catch {
            isInTrouble = true
            return false
        }
    }

    /// Opens a voyage, if there is anything of it to show.
    public func open(_ id: String) { game.openFar(id) }

    /// Gives a voyage up, or puts away one that the partner left.
    public func leave(_ id: String) async {
        do {
            try await office.leave(id)
            matches.removeAll { $0.id == id }
            game.forgetFar(id)
        } catch { isInTrouble = true }
    }
}
