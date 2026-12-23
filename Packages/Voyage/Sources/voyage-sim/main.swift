// Plays voyages between bot partners and prints how they went.
// swift run -c release voyage-sim [games]
import Partners
import Voyage

let games = CommandLine.arguments.dropFirst().first.flatMap { Int($0) } ?? 300

func percent(_ part: Int, _ whole: Int) -> String { whole == 0 ? "-" : "\((part * 100 + whole / 2) / whole)%" }

func run(_ charter: Charter, collector: Skill, curator: Skill, asks: Bool) throws {
    let stops = charter.boxes.count
    var paint = Array(repeating: 0, count: stops)
    var name = paint
    var open = paint
    var scores: [Int] = []
    var standings: [Standing: Int] = [:]
    for game in 0..<games {
        var voyage = Voyage(seed: UInt64(game), charter: charter)
        while voyage.phase != .home {
            guard let role = voyage.turn else {
                try voyage.make(.sailOn)
                continue
            }
            if voyage.phase == .asking {
                open[voyage.stop] += (0..<Charter.specimens).map { voyage.openPaints(for: $0).count }.reduce(0, +)
                if !asks {
                    try voyage.make(.ask([nil, nil, nil]))
                    continue
                }
            }
            guard let move = Partner.move(in: voyage, as: role, skill: role == .collector ? collector : curator) else {
                fatalError("no move")
            }
            try voyage.make(move)
        }
        for stop in 0..<stops {
            for mark in voyage.marks(at: stop) {
                paint[stop] += mark.paintRight ? 1 : 0
                name[stop] += mark.nameRight ? 1 : 0
            }
        }
        scores.append(voyage.score)
        standings[voyage.standing, default: 0] += 1
    }
    let each = games * Charter.specimens
    print(
        "\(charter.kind.rawValue), \(collector.rawValue) Collector, \(curator.rawValue) Curator\(asks ? "" : ", no questions"):",
        "mean score \(Double(scores.reduce(0, +) * 10 / games) / 10) of \(charter.bestScore)")
    print("  paint right by stop:", paint.map { percent($0, each) }.joined(separator: " "))
    print("  name right by stop: ", name.map { percent($0, each) }.joined(separator: " "))
    print("  paints left open by the letter:", open.map { "\(Double($0 * 10 / each) / 10)" }.joined(separator: " "))
    print("  standings:", Standing.allCases.map { "\($0) \(percent(standings[$0, default: 0], games))" }.joined(separator: ", "))
}

for charter in [Charter.voyage, .packet] {
    for (collector, curator) in [(Skill.apprentice, Skill.apprentice), (.able, .able), (.seasoned, .seasoned)] {
        try run(charter, collector: collector, curator: curator, asks: true)
    }
    try run(charter, collector: .seasoned, curator: .seasoned, asks: false)
}
