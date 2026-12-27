import Desk
@preconcurrency import GameKit
import Observation
import SwiftUI

/// Play with partners far away: signing in to Game Center, and keeping up with what comes from it.
@MainActor
@Observable
final class Online {
    #if os(macOS)
        typealias Screen = NSViewController
    #else
        typealias Screen = UIViewController
    #endif

    let post: Correspondence
    /// Game Center's own sign-in screen, kept until the player asks for it, so that nobody else is interrupted.
    private var signInScreen: Screen?
    /// Whether a parent or a manager has turned online play off.
    private(set) var isRestricted = false
    @ObservationIgnored private let game: Game
    @ObservationIgnored private let gameCenter: GameCenterOffice?
    @ObservationIgnored private var isWatching = false

    var canSignIn: Bool { signInScreen != nil }

    init(game: Game) {
        self.game = game
        #if DEBUG
            if Launch.test != nil {
                gameCenter = nil
                let office = StandInOffice(isOpen: Launch.test == "far" || Rehearsal(Launch.test) != nil)
                let post = Correspondence(game: game, office: office)
                self.post = post
                office.didAnswer = { Task { await post.refresh() } }
                return
            }
        #endif
        let office = GameCenterOffice()
        gameCenter = office
        post = Correspondence(game: game, office: office)
    }

    /// Signs in, and then follows the player's matches for as long as the app is open, whichever windows come and go.
    func watch() {
        guard !isWatching else { return }
        isWatching = true
        guard let gameCenter else {
            Task { await post.refresh() }
            return
        }
        #if os(macOS)
            guard Entitlement.isHeld("com.apple.developer.game-center") else { return }
        #endif
        GKLocalPlayer.local.authenticateHandler = { [weak self] screen, _ in
            // GameKit calls this on the main thread.
            MainActor.assumeIsolated { self?.didAnswer(screen) }
        }
        Task {
            for await event in gameCenter.events() {
                await post.refresh()
                if event.isChosen { post.open(event.id) }
            }
        }
    }

    private func didAnswer(_ screen: Screen?) {
        signInScreen = screen
        isRestricted = GKLocalPlayer.local.isAuthenticated && GKLocalPlayer.local.isMultiplayerGamingRestricted
        Task { await post.refresh() }
    }

    func signIn() {
        guard let signInScreen else { return }
        #if os(macOS)
            NSApplication.shared.keyWindow?.contentViewController?.presentAsSheet(signInScreen)
        #else
            let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            var top = scenes.compactMap(\.keyWindow).first?.rootViewController
            while let next = top?.presentedViewController { top = next }
            top?.present(signInScreen, animated: true)
        #endif
    }
}

/// Carries parcels by Game Center's turn-based matches. The first participant is the Collector.
@MainActor
final class GameCenterOffice: PostOffice {
    /// Something happened in a match. It is chosen when the player opened it from outside the app.
    struct Event: Sendable {
        let id: String
        let isChosen: Bool
    }

    struct Missing: Error {}

    private var known: [String: GKTurnBasedMatch] = [:]
    private var players: [String: GKPlayer] = [:]
    private let listener = Listener()

    var isOpen: Bool { GKLocalPlayer.local.isAuthenticated && !GKLocalPlayer.local.isMultiplayerGamingRestricted }

    func events() -> AsyncStream<Event> {
        let (stream, continuation) = AsyncStream<Event>.makeStream()
        listener.continuation = continuation
        GKLocalPlayer.local.register(listener)
        return stream
    }

    func friends() async -> [Friend] {
        // Game Center asks the player once whether the game may see their friends. A refusal lists nobody.
        guard isOpen, let found = try? await GKLocalPlayer.local.loadFriends() else { return [] }
        for player in found { players[player.gamePlayerID] = player }
        return found.map { Friend(id: $0.gamePlayerID, name: $0.displayName) }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    func matches() async throws -> [PostedMatch] {
        let found: [GKTurnBasedMatch]? = try await GKTurnBasedMatch.loadMatches()
        var posted: [PostedMatch] = []
        for match in found ?? [] {
            if let one = try await post(match) { posted.append(one) }
        }
        return posted
    }

    func begin(with friend: Friend?) async throws -> PostedMatch {
        let request = GKMatchRequest()
        request.minPlayers = 2
        request.maxPlayers = 2
        if let friend, let player = players[friend.id] { request.recipients = [player] }
        guard let match = try await post(GKTurnBasedMatch.find(for: request)) else { throw Missing() }
        return match
    }

    func pass(_ id: String, data: Data) async throws {
        let match = try find(id)
        guard let partner = partner(in: match) else { throw Missing() }
        try await match.endTurn(withNextParticipants: [partner], turnTimeout: GKTurnTimeoutNone, match: data)
    }

    func finish(_ id: String, data: Data) async throws {
        try await end(find(id), data: data)
    }

    func leave(_ id: String) async throws {
        let match = try find(id)
        if match.status != .ended {
            let isPlayersTurn = isLocal(match.currentParticipant)
            if isPlayersTurn, let partner = partner(in: match), !hasLeft(partner) {
                let data: Data? = try await match.loadMatchData()
                try await match.participantQuitInTurn(
                    with: .quit, nextParticipants: [partner], turnTimeout: GKTurnTimeoutNone, match: data ?? Data())
            } else if isPlayersTurn {
                let data: Data? = try await match.loadMatchData()
                try await end(match, data: data ?? Data())
            } else {
                try await match.participantQuitOutOfTurn(with: .quit)
            }
        }
        try await match.remove()
        known[id] = nil
    }

    // MARK: - Pieces

    private func find(_ id: String) throws -> GKTurnBasedMatch {
        guard let match = known[id] else { throw Missing() }
        return match
    }

    private func isLocal(_ participant: GKTurnBasedParticipant?) -> Bool {
        participant?.player?.gamePlayerID == GKLocalPlayer.local.gamePlayerID
    }

    private func partner(in match: GKTurnBasedMatch) -> GKTurnBasedParticipant? {
        match.participants.first { !isLocal($0) }
    }

    private func hasLeft(_ participant: GKTurnBasedParticipant) -> Bool {
        participant.matchOutcome == .quit || participant.status == .declined
    }

    /// The partners win or lose together, so Game Center is told of a tie.
    private func end(_ match: GKTurnBasedMatch, data: Data) async throws {
        for participant in match.participants where participant.matchOutcome == .none { participant.matchOutcome = .tied }
        try await match.endMatchInTurn(withMatch: data)
    }

    /// Nil for a match that the player has given up.
    private func post(_ match: GKTurnBasedMatch) async throws -> PostedMatch? {
        known[match.matchID] = match
        guard let seat = match.participants.firstIndex(where: { isLocal($0) }), match.participants[seat].matchOutcome != .quit
        else { return nil }
        let data: Data? = try await match.loadMatchData()
        let partner = partner(in: match)
        return PostedMatch(
            id: match.matchID, seat: seat == 0 ? .collector : .curator, partner: partner?.player?.displayName,
            isPlayersTurn: match.status != .ended && isLocal(match.currentParticipant), isOver: match.status == .ended,
            partnerHasLeft: partner.map(hasLeft) ?? false, data: data ?? Data())
    }

    /// Hears from GameKit, which calls on the main thread.
    @MainActor
    private final class Listener: NSObject, GKLocalPlayerListener {
        var continuation: AsyncStream<Event>.Continuation?

        nonisolated func player(_ player: GKPlayer, receivedTurnEventFor match: GKTurnBasedMatch, didBecomeActive: Bool) {
            let event = Event(id: match.matchID, isChosen: didBecomeActive)
            MainActor.assumeIsolated { _ = continuation?.yield(event) }
        }

        nonisolated func player(_ player: GKPlayer, matchEnded match: GKTurnBasedMatch) {
            let event = Event(id: match.matchID, isChosen: false)
            MainActor.assumeIsolated { _ = continuation?.yield(event) }
        }
    }
}
