import Foundation
import Partners
import Testing
import Voyage

@testable import Desk

/// Carries parcels between two players on one table.
@MainActor
final class TableTop {
    struct Match {
        var players: [String?]
        var turn = 0
        var data = Data()
        var isOver = false
        var left: Set<Int> = []
    }
    var matches: [String: Match] = [:]
    var isDown = false
    var sent = 0

    func desk(_ player: String) -> TableSide { TableSide(player: player, table: self) }
}

/// One player's side of the table.
@MainActor
final class TableSide: PostOffice {
    struct Down: Error {}
    let player: String
    let table: TableTop
    var isOpen = true

    init(player: String, table: TableTop) {
        self.player = player
        self.table = table
    }

    private func seat(_ match: TableTop.Match) -> Int? { match.players.firstIndex(of: player) }

    private func posted(_ id: String, _ match: TableTop.Match) -> PostedMatch? {
        guard let seat = seat(match), !match.left.contains(seat) else { return nil }
        return PostedMatch(
            id: id, seat: seat == 0 ? .collector : .curator, partner: match.players[1 - seat],
            isPlayersTurn: match.turn == seat && !match.isOver, isOver: match.isOver,
            partnerHasLeft: match.left.contains(1 - seat) && !match.isOver, data: match.data)
    }

    func friends() async -> [Friend] { [Friend(id: "bob", name: "Bob")] }

    func matches() async throws -> [PostedMatch] {
        await Task.yield()
        if table.isDown { throw Down() }
        return table.matches.sorted { $0.key < $1.key }.compactMap { posted($0.key, $0.value) }
    }

    func begin(with friend: Friend?) async throws -> PostedMatch {
        if table.isDown { throw Down() }
        if friend == nil, let open = table.matches.first(where: { $0.value.players[1] == nil && $0.value.turn == 1 }) {
            table.matches[open.key]?.players[1] = player
            return try #require(posted(open.key, table.matches[open.key] ?? open.value))
        }
        let id = "match-\(table.matches.count)"
        let match = TableTop.Match(players: [player, friend?.id])
        table.matches[id] = match
        return try #require(posted(id, match))
    }

    func pass(_ id: String, data: Data) async throws {
        await Task.yield()
        if table.isDown { throw Down() }
        let match = try #require(table.matches[id])
        #expect(match.turn == seat(match), "only the player whose turn it is may send")
        table.matches[id]?.data = data
        table.matches[id]?.turn = 1 - match.turn
        table.sent += 1
    }

    func finish(_ id: String, data: Data) async throws {
        try await pass(id, data: data)
        table.matches[id]?.isOver = true
    }

    func leave(_ id: String) async throws {
        if table.isDown { throw Down() }
        let match = try #require(table.matches[id])
        table.matches[id]?.left.insert(try #require(seat(match)))
    }
}

@MainActor
@Suite("Partners far away")
struct CorrespondenceTests {
    struct Player {
        let game: Game
        let post: Correspondence
        let desk: TableSide
    }
    let table = TableTop()

    func player(_ name: String, file: LogbookFile? = nil) -> Player {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let game = Game(file: file ?? LogbookFile(url: folder.appendingPathComponent("logbook.json")), newSeed: { 77 })
        let desk = table.desk(name)
        return Player(game: game, post: Correspondence(game: game, office: desk), desk: desk)
    }

    /// Takes the player's whole turn, and sends it.
    func takeTurn(_ player: Player) async throws {
        while let sailing = player.game.sailing, sailing.isPlayersTurn {
            var copy = sailing
            try playTurn(&copy) { player.game.perform($0) }
            #expect(player.game.notice == nil)
        }
        await player.post.refresh()
    }

    /// Two players, with the first letters sent and the second player at the desk.
    func underWay() async throws -> (alice: Player, bob: Player, id: String) {
        let alice = player("alice")
        let bob = player("bob")
        await alice.post.begin(with: Friend(id: "bob", name: "Bob"))
        #expect(alice.game.sailing?.seat == .collector)
        try await takeTurn(alice)
        await bob.post.refresh()
        let row = try #require(bob.post.rows.first)
        #expect(row.state == .yours && row.seat == .curator && row.partner == "alice")
        bob.post.open(row.id)
        return (alice, bob, row.id)
    }

    @Test("Two far players sail a whole voyage, see every unveiling, and both have it in the journal")
    func wholeVoyage() async throws {
        let (alice, bob, _) = try await underWay()
        var seen = [Set<Int>(), Set<Int>()]
        for _ in 0..<60 {
            for (index, player) in [alice, bob].enumerated() {
                await player.post.refresh()
                guard let sailing = player.game.sailing, sailing.voyage.phase != .home else { continue }
                if sailing.voyage.phase == .unveiled {
                    seen[index].insert(sailing.voyage.stop)
                    player.game.perform(.sailOn)
                }
                try await takeTurn(player)
            }
        }
        #expect(seen == [Set(0..<5), Set(0..<5)])
        let entries = [alice, bob].map { $0.game.logbook.journal }
        #expect(entries.map(\.count) == [1, 1])
        #expect(entries[0][0].score == entries[1][0].score && entries[0][0].prints == entries[1][0].prints)
        for player in [alice, bob] {
            player.game.leave()
            await player.post.refresh()
            await player.post.refresh()
            #expect(player.post.rows.isEmpty)
            #expect(player.game.logbook.far.isEmpty)
            #expect(player.game.logbook.current == nil)
        }
        #expect(table.matches.values.first?.left == [0, 1])
    }

    @Test("A partner who goes ahead doesn't hide the true colors")
    func unveilingWaits() async throws {
        let (alice, bob, _) = try await underWay()
        while bob.game.sailing?.voyage.phase != .unveiled {
            try await takeTurn(bob)
            await alice.post.refresh()
            try await takeTurn(alice)
            await bob.post.refresh()
        }
        #expect(alice.game.sailing?.voyage.phase == .unveiled)
        #expect(bob.post.rows.first?.state == .waiting && alice.post.rows.first?.state == .yours)
        alice.game.perform(.sailOn)
        try await takeTurn(alice)
        await bob.post.refresh()
        #expect(bob.game.sailing?.voyage.phase == .unveiled && bob.game.sailing?.voyage.stop == 0)
        #expect(bob.post.rows.first?.state == .yours)
        bob.game.perform(.sailOn)
        #expect(bob.game.sailing?.voyage.stop == 1 && bob.game.sailing?.isPlayersTurn == true)
    }

    @Test("A move made with no connection is kept, and sent once when there is one")
    func offline() async throws {
        let (_, bob, id) = try await underWay()
        table.isDown = true
        try await takeTurn(bob)
        #expect(bob.post.isInTrouble)
        #expect(bob.post.rows.first?.state == .unsent)
        let sent = table.sent
        table.isDown = false
        await bob.post.refresh()
        await bob.post.refresh()
        #expect(table.sent == sent + 1)
        #expect(!bob.post.isInTrouble && bob.post.rows.first?.state == .waiting)
        #expect(table.matches[id]?.turn == 0)
    }

    @Test("Unsent moves and drafts are there after the app is opened again")
    func relaunch() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let file = LogbookFile(url: folder.appendingPathComponent("logbook.json"))
        let before = player("alice", file: file)
        await before.post.begin(with: nil)
        let id = try #require(before.post.rows.first?.id)
        before.game.perform(.relation(.nearer))
        let after = player("alice", file: file)
        await after.post.refresh()
        after.post.open(id)
        #expect(after.game.sailing?.draft.relation == .nearer)
        #expect(after.post.rows.first?.partner == nil)
    }

    @Test("The same player can go on from another device")
    func anotherDevice() async throws {
        let (alice, bob, id) = try await underWay()
        let second = player("alice")
        try await takeTurn(bob)
        await second.post.refresh()
        second.post.open(id)
        #expect(second.game.sailing?.isPlayersTurn == true)
        try await takeTurn(second)
        // The first device has an older story, and takes the newer one without sending anything.
        let sent = table.sent
        await alice.post.refresh()
        #expect(table.sent == sent)
        #expect(alice.game.logbook.far[id]?.parcel == second.game.logbook.far[id]?.parcel)
    }

    @Test("When two devices of one player disagree, what was sent wins")
    func devicesDisagree() async throws {
        let (_, bob, id) = try await underWay()
        let second = player("bob")
        await second.post.refresh()
        second.post.open(id)
        table.isDown = true
        second.game.perform(.commit)
        await second.post.refresh()
        table.isDown = false
        bob.game.perform(.ask(Inquiry(number: bob.game.sailing?.voyage.landfall.page.first ?? 0, kingdom: .animal)))
        if bob.game.notice != nil {
            bob.game.perform(.ask(Inquiry(number: bob.game.sailing?.voyage.landfall.page.first ?? 0, kingdom: .vegetable)))
        }
        try #require(bob.game.notice == nil)
        bob.game.perform(.commit)
        await bob.post.refresh()
        await second.post.refresh()
        #expect(second.game.logbook.far[id]?.parcel == bob.game.logbook.far[id]?.parcel)
        #expect(second.game.sailing == second.game.logbook.far[id]?.sailing)
    }

    @Test("Giving up tells the partner, who can put the voyage away")
    func givingUp() async throws {
        let (alice, bob, id) = try await underWay()
        await bob.post.leave(id)
        #expect(bob.post.rows.isEmpty && bob.game.sailing == nil && bob.game.logbook.far.isEmpty)
        await alice.post.refresh()
        #expect(alice.post.rows.first?.state == .partnerLeft && alice.post.rows.first?.canOpen == false)
        await alice.post.leave(id)
        #expect(alice.post.rows.isEmpty)
    }

    @Test("Anyone joins a voyage that is waiting, as the Curator")
    func anyone() async throws {
        let alice = player("alice")
        let bob = player("bob")
        await alice.post.begin(with: nil)
        try await takeTurn(alice)
        await bob.post.begin(with: nil)
        #expect(bob.game.sailing?.seat == .curator && bob.game.sailing?.isPlayersTurn == true)
        #expect(table.matches.count == 1)
    }

    @Test("A far voyage leaves the voyage in progress alone")
    func currentIsKept() async throws {
        let alice = player("alice")
        alice.game.startAlone(as: .curator)
        let current = alice.game.logbook.current
        alice.game.leave()
        await alice.post.begin(with: nil)
        try await takeTurn(alice)
        #expect(alice.game.logbook.current == current)
        alice.game.leave()
        alice.game.resume()
        alice.game.perform(.look(at: 1))
        #expect(alice.game.logbook.current?.draft.inView == 1)
        #expect(alice.game.logbook.far.values.first?.sailing.draft.inView == 0)
    }

    @Test("Parcels that are newer, spoiled, or against the rules are refused, and change nothing")
    func badParcels() async throws {
        let (alice, _, id) = try await underWay()
        let before = alice.game.logbook.far[id]
        let bad: [(Data, Correspondence.State)] = [
            (Data(#"{"version": 2, "seed": 1, "surprise": []}"#.utf8), .tooNew),
            (Data("not a parcel".utf8), .unreadable),
            (try Parcel(seed: 77, moves: [.sailOn]).data(), .unreadable),
            (try Parcel(seed: 77, moves: [.send(Array(repeating: Letter([.darker(than: 999)]), count: 3))]).data(), .unreadable),
        ]
        for (data, state) in bad {
            table.matches[id]?.data = data
            await alice.post.refresh()
            #expect(alice.post.rows.first?.state == state)
            #expect(alice.game.logbook.far[id] == before)
        }
    }

    @Test("Signed out, there is nothing to show, and the voyages are kept")
    func signedOut() async throws {
        let (alice, _, id) = try await underWay()
        alice.desk.isOpen = false
        await alice.post.refresh()
        #expect(!alice.post.isOpen && alice.post.rows.isEmpty)
        #expect(alice.game.logbook.far[id] != nil)
    }

    @Test("A whole voyage fits in a Game Center parcel")
    func size() async throws {
        var voyage = Voyage(seed: 5)
        var moves: [Move] = []
        while voyage.phase != .home {
            let move = voyage.turn.flatMap { Partner.move(in: voyage, as: $0, skill: .seasoned) } ?? .sailOn
            try voyage.make(move)
            moves.append(move)
        }
        #expect(try Parcel(seed: 5, moves: moves).data().count < 16_000)
    }
}

@Suite("Instructions")
struct InstructionTests {
    @Test("Nobody is said to be at work while the true colors are shown")
    func unveiled() throws {
        var sailing = Sailing(voyage: Voyage(seed: 9), company: .bot(playerSits: .curator, .able))
        while sailing.voyage.phase != .unveiled {
            if sailing.isBotsTurn { sailing.letPartnerMove() } else { try playTurn(&sailing) }
        }
        #expect(Phrases.instruction(sailing).isEmpty)
    }
}
