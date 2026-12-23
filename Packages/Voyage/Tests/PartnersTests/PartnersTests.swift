import ColorBook
import Foundation
import Testing
import Voyage

@testable import Partners

@Suite("Partners")
struct PartnersTests {
    func play(seed: UInt64, charter: Charter = .voyage, collector: Skill, curator: Skill) throws -> Voyage {
        var voyage = Voyage(seed: seed, charter: charter)
        while voyage.phase != .home {
            guard let role = voyage.turn else {
                try voyage.make(.sailOn)
                continue
            }
            let move = try #require(Partner.move(in: voyage, as: role, skill: role == .collector ? collector : curator))
            try voyage.make(move)
        }
        return voyage
    }

    @Test("Bots only make moves the rules allow", arguments: Skill.allCases)
    func legal(skill: Skill) throws {
        for seed in 0..<15 as Range<UInt64> {
            _ = try play(seed: seed, collector: skill, curator: skill)
            _ = try play(seed: seed, charter: .packet, collector: skill, curator: skill)
        }
    }

    @Test("A bot moves only on its own turn")
    func ownTurn() {
        #expect(Partner.move(in: Voyage(seed: 1), as: .curator, skill: .able) == nil)
        #expect(Partner.move(in: Voyage(seed: 1), as: .collector, skill: .able) != nil)
    }

    @Test("The same voyage gets the same moves every time")
    func deterministic() throws {
        #expect(
            try play(seed: 9, collector: .able, curator: .seasoned) == play(seed: 9, collector: .able, curator: .seasoned))
    }

    @Test("More skilled partners bring home more")
    func skillLadder() throws {
        let totals = try Skill.allCases.map { skill in
            try (0..<30 as Range<UInt64>).map { try play(seed: $0, collector: skill, curator: skill).score }.reduce(0, +)
        }
        #expect(totals[0] < totals[1] && totals[1] < totals[2])
    }

    @Test("The Curator bot never peeks: changing the truth behind the same letters changes nothing")
    func curatorIsBlind() throws {
        for seed in 0..<20 as Range<UInt64> {
            var voyage = Voyage(seed: seed)
            try voyage.make(try #require(Partner.move(in: voyage, as: .collector, skill: .able)))
            var other = try altered(voyage)
            for skill in Skill.allCases {
                #expect(
                    Partner.move(in: voyage, as: .curator, skill: skill) == Partner.move(in: other, as: .curator, skill: skill))
            }
            try voyage.make(.ask([nil, nil, nil]))
            try other.make(.ask([nil, nil, nil]))
            #expect(Partner.move(in: voyage, as: .curator, skill: .able) == Partner.move(in: other, as: .curator, skill: .able))
        }
    }

    /// The same voyage, letters and all, with other colors from the box as the first stop's specimens.
    func altered(_ voyage: Voyage) throws -> Voyage {
        let coded = try JSONEncoder().encode(voyage)
        var fields = try #require(JSONSerialization.jsonObject(with: coded) as? [String: Any])
        var landfalls = try #require(fields["landfalls"] as? [[String: Any]])
        let decoys = voyage.landfall.box.filter { !voyage.landfall.specimens.contains($0) }
        landfalls[0]["specimens"] = Array(decoys.prefix(Charter.specimens))
        fields["landfalls"] = landfalls
        let result = try JSONDecoder().decode(Voyage.self, from: JSONSerialization.data(withJSONObject: fields))
        #expect(result.landfall.specimens != voyage.landfall.specimens && result.landfall.box == voyage.landfall.box)
        return result
    }
}

@Suite("Matching")
struct MatchingTests {
    @Test("It finds the cheapest pairing")
    func cheapest() {
        #expect(Matching.cheapest([[4, 1, 3], [2, 0, 5], [3, 2, 2]]) == [1, 0, 2])
        #expect(Matching.cheapest([[1]]) == [0])
        #expect(Matching.cheapest([]).isEmpty)
    }

    @Test("It agrees with trying every pairing")
    func agreesWithBruteForce() {
        func best(_ costs: [[Int]], _ row: Int, _ used: Set<Int>) -> Int {
            guard row < costs.count else { return 0 }
            return costs.indices.filter { !used.contains($0) }
                .map { costs[row][$0] + best(costs, row + 1, used.union([$0])) }.min() ?? 0
        }
        var rng = SeededRNG(seed: 2)
        for size in 2...6 {
            for _ in 0..<20 {
                let costs = (0..<size).map { _ in (0..<size).map { _ in rng.below(100) } }
                let found = Matching.cheapest(costs)
                #expect(Set(found).count == size)
                #expect(zip(costs, found).map { $0[$1] }.reduce(0, +) == best(costs, 0, []))
            }
        }
    }
}
