#if DEBUG
    import Desk
    import Foundation
    import Partners
    import Voyage

    /// Stands in for Game Center in the UI tests. Its partner is a bot that answers each parcel at once, and asks nothing.
    @MainActor
    final class StandInOffice: PostOffice {
        let isOpen: Bool
        /// Called when the partner has answered, as Game Center tells the app of a turn.
        var didAnswer: @MainActor () -> Void = {}
        private var open: [PostedMatch] = []

        init(isOpen: Bool) { self.isOpen = isOpen }

        func friends() async -> [Friend] { [Friend(id: "alice", name: "Alice"), Friend(id: "bob", name: "Bob")] }

        func matches() async throws -> [PostedMatch] { open }

        func begin(with friend: Friend?) async throws -> PostedMatch {
            let match = PostedMatch(
                id: "match-\(open.count)", seat: .collector, partner: friend?.name ?? "Alice", isPlayersTurn: true)
            open.append(match)
            return match
        }

        func pass(_ id: String, data: Data) async throws {
            guard let index = open.firstIndex(where: { $0.id == id }) else { return }
            let parcel = try Parcel(data: data)
            var voyage = Voyage(seed: parcel.seed)
            for move in parcel.moves { try voyage.make(move) }
            var moves = parcel.moves
            while voyage.turn == .curator {
                let move: Move? =
                    voyage.phase == .asking
                    ? .ask([nil, nil, nil]) : Partner.move(in: voyage, as: .curator, skill: .able)
                guard let move else { return }
                try voyage.make(move)
                moves.append(move)
            }
            open[index].data = try Parcel(seed: parcel.seed, moves: moves).data()
            didAnswer()
        }

        func finish(_ id: String, data: Data) async throws {}

        func leave(_ id: String) async throws { open.removeAll { $0.id == id } }
    }
#endif
