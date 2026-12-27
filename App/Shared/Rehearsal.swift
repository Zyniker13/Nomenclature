#if DEBUG
    import Desk
    import Foundation
    import Partners
    import Voyage

    /// A logbook that has been played in, with a voyage open at a good moment, for the App Store's pictures. Bots play it, so
    /// every picture shows something that can happen.
    enum Rehearsal: String {
        case home = "store-home"
        case collector = "store-collector"
        case curator = "store-curator"
        case unveiled = "store-unveiled"

        init?(_ test: String?) {
            guard let test, let rehearsal = Rehearsal(rawValue: test) else { return nil }
            self = rehearsal
        }

        @MainActor
        func game() -> Game {
            let folder = URL.temporaryDirectory.appending(path: "nomenclature-test-\(UUID().uuidString)")
            let file = LogbookFile(url: folder.appending(path: "logbook.json"))
            var logbook = Logbook()
            logbook.hasFinishedGuide = true
            for day in 1...6 {
                let voyage = played(seed: UInt64(day)) { $0.phase == .home }
                let role = day.isMultiple(of: 2) ? Role.collector : .curator
                logbook.keep(
                    Sailing(voyage: voyage, company: .bot(playerSits: role, .seasoned)), on: Day(year: 1821, month: 5, day: day))
            }
            logbook.keep(sailing(), on: Day(year: 1821, month: 5, day: 7))
            try? file.write(logbook)
            return Game(file: file, newSeed: { 1_821 })
        }

        private func sailing() -> Sailing {
            switch self {
            case .home, .unveiled:
                // The first voyage in which three plates in a row come out right.
                let voyage = (1...200).lazy
                    .map { seed in played(seed: seed) { $0.stop == 1 && $0.phase == .unveiled } }
                    .first { voyage in voyage.marks(at: 1).allSatisfy { $0.points == PlateMark.best } }
                return Sailing(voyage: voyage ?? Voyage(seed: 1), company: .bot(playerSits: .curator, .able))
            case .collector:
                let voyage = played(seed: 1_821) { $0.stop == 1 && $0.phase == .writing }
                var sailing = Sailing(voyage: voyage, company: .bot(playerSits: .collector, .able))
                if case .send(let letters) = Partner.move(in: voyage, as: .collector, skill: .seasoned) {
                    for comparison in letters[0].comparisons.prefix(2) { write(comparison, in: &sailing) }
                }
                return sailing
            case .curator:
                let voyage = played(seed: 1_821) { $0.stop == 1 && $0.phase == .printing }
                var sailing = Sailing(voyage: voyage, company: .bot(playerSits: .curator, .able))
                if case .print(let plates) = Partner.move(in: voyage, as: .curator, skill: .seasoned) {
                    for index in 0...1 {
                        for deed in [Deed.look(at: index), .paint(plates[index].paint), .name(plates[index].name)] {
                            try? sailing.perform(deed)
                        }
                    }
                }
                return sailing
            }
        }

        private func write(_ comparison: Comparison, in sailing: inout Sailing) {
            let relation: Relation =
                switch comparison {
                case .lighter: .lighter
                case .darker: .darker
                case .bolder: .bolder
                case .duller: .duller
                case .nearer: .nearer
                }
            for deed in [Deed.relation(relation)] + comparison.references.map(Deed.reference) { try? sailing.perform(deed) }
        }

        /// Plays a voyage between two bots until it is where it should be.
        private func played(seed: UInt64, until isThere: (Voyage) -> Bool) -> Voyage {
            var voyage = Voyage(seed: seed)
            while !isThere(voyage), voyage.phase != .home {
                let move = voyage.turn.flatMap { Partner.move(in: voyage, as: $0, skill: .seasoned) } ?? .sailOn
                guard (try? voyage.make(move)) != nil else { break }
            }
            return voyage
        }
    }
#endif
