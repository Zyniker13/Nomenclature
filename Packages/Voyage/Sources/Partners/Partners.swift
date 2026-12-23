import ColorBook
import Voyage

/// How well a bot partner writes, reads, and knows nature.
public enum Skill: String, Codable, CaseIterable, Sendable {
    case apprentice, able, seasoned

    /// How far off the partner's idea of a name's color may be, in the units of `ColorPoint`.
    var vagueness: Int {
        switch self {
        case .apprentice: 1_100
        case .able: 650
        case .seasoned: 300
        }
    }
}

/// A partner who decides from its own seat only. `CollectorBot` never looks at the box or the names, and `CuratorBot`
/// never looks at the specimens.
public enum Partner {
    /// The bot's move, or nil when it isn't the bot's turn.
    public static func move(in voyage: Voyage, as role: Role, skill: Skill) -> Move? {
        guard voyage.turn == role else { return nil }
        let salt = UInt64(voyage.stop * 8 + (role == .collector ? 1 : 2))
        var rng = SeededRNG(seed: SeededRNG.dealSeed(sessionSeed: voyage.seed, index: salt))
        switch voyage.phase {
        case .writing:
            return .send(
                voyage.landfall.specimens.map { CollectorBot.letter(for: $0, card: voyage.card, skill: skill, rng: &rng) }
            )
        case .answering:
            return .answer(
                zip(voyage.landfall.specimens, voyage.landfall.inquiries).map { specimen, inquiry in
                    inquiry.map { Likeness.honest(for: specimen, about: $0) }
                })
        case .asking: return .ask(CuratorBot(desk: CuratorDesk(voyage), skill: skill, rng: &rng).inquiries())
        case .printing: return .print(CuratorBot(desk: CuratorDesk(voyage), skill: skill, rng: &rng).plates())
        case .unveiled, .home: return nil
        }
    }
}

enum CollectorBot {
    /// Colors spread evenly through the range that paint can reach. The Collector has no book, so it asks how much of
    /// this range a comparison rules out, not how many of the book's colors.
    static let range: [ColorPoint] = {
        var points: [ColorPoint] = []
        for lightness in stride(from: 1_500, through: 9_500, by: 1_000) {
            for a in stride(from: -1_500, through: 1_500, by: 500) {
                for b in stride(from: -1_500, through: 1_500, by: 500) {
                    let chroma = integerRoot(a * a + b * b)
                    // Very light and very dark paints can't be bold.
                    let room = min(lightness, 10_500 - lightness) / 2
                    if chroma <= min(1_600, room) {
                        points.append(ColorPoint(lightness: lightness, a: a, b: b, chroma: chroma, hue: 0))
                    }
                }
            }
        }
        return points
    }()

    static func integerRoot(_ value: Int) -> Int {
        var root = 0
        while (root + 1) * (root + 1) <= value { root += 1 }
        return root
    }

    static func letter(for specimen: Int, card: [Int], skill: Skill, rng: inout SeededRNG) -> Letter {
        let color = Book.point(specimen)
        var options = rng.shuffled(Comparison.all(from: card).filter { $0.verdict(for: color) == .so })
        // A less able writer notices only some of what could be said.
        switch skill {
        case .apprentice: options = Array(options.prefix(8))
        case .able: options = Array(options.prefix(40))
        case .seasoned: break
        }
        var open = range
        var lines: [Comparison] = []
        while lines.count < Letter.limit, !options.isEmpty {
            let ruledOut = options.map { option in open.count { option.verdict(for: $0) == .notSo } }
            guard let most = ruledOut.max(), most > 0 || lines.isEmpty, let best = ruledOut.firstIndex(of: most) else { break }
            let line = options.remove(at: best)
            open.removeAll { line.verdict(for: $0) == .notSo }
            lines.append(line)
        }
        return Letter(lines)
    }
}

/// What lies on the Curator's desk, and nothing else.
public struct CuratorDesk: Sendable {
    public let box: [Int]
    public let page: [Int]
    public let open: [[Int]]
    public let inquiries: [Inquiry?]
    public let answers: [Likeness?]
    public let stamps: Int
    public let stopsLeft: Int

    public init(_ voyage: Voyage) {
        box = voyage.landfall.box
        page = voyage.landfall.page
        open = (0..<Charter.specimens).map { voyage.openPaints(for: $0) }
        inquiries = voyage.landfall.inquiries
        answers = voyage.landfall.answers
        stamps = voyage.stamps
        stopsLeft = voyage.landfalls.count - voyage.stop
    }
}

struct CuratorBot {
    let desk: CuratorDesk
    /// The color the bot imagines for each name on the page.
    let imagined: [Int: ColorPoint]
    /// Which paint the bot believes each name belongs to.
    let paintOfName: [Int: Int]
    let nameOfPaint: [Int: Int]

    init(desk: CuratorDesk, skill: Skill, rng: inout SeededRNG) {
        self.desk = desk
        var imagined: [Int: ColorPoint] = [:]
        for name in desk.page {
            let real = Book.point(name)
            let spread = skill.vagueness
            // Two draws added together make a small error likelier than a large one.
            func off() -> Int { rng.below(spread + 1) + rng.below(spread + 1) - spread }
            imagined[name] = Self.point(lightness: real.lightness + off(), a: real.a + off() / 2, b: real.b + off() / 2)
        }
        self.imagined = imagined
        let costs = desk.page.map { name in
            desk.box.map { paint in imagined[name].map { $0.squaredDistance(to: Book.point(paint)) } ?? 0 }
        }
        let match = Matching.cheapest(costs)
        paintOfName = Dictionary(uniqueKeysWithValues: desk.page.indices.map { (desk.page[$0], desk.box[match[$0]]) })
        nameOfPaint = Dictionary(uniqueKeysWithValues: desk.page.indices.map { (desk.box[match[$0]], desk.page[$0]) })
    }

    private static func point(lightness: Int, a: Int, b: Int) -> ColorPoint {
        ColorPoint(lightness: lightness, a: a, b: b, chroma: CollectorBot.integerRoot(a * a + b * b), hue: 0)
    }

    /// The answer the bot expects about a paint, from the color it imagines for the name.
    private func expected(_ paint: Int, asking name: Int) -> Likeness {
        if paintOfName[name] == paint { return .same }
        let distance = imagined[name].map { $0.distance(to: Book.point(paint)) } ?? 0
        return distance <= Likeness.closeReach ? .close : .farOff
    }

    func inquiries() -> [Inquiry?] {
        // Spend stamps where they settle the most, and keep a fair share for the stops to come.
        let share = min(desk.stamps, (desk.stamps + desk.stopsLeft - 1) / max(desk.stopsLeft, 1))
        var best: [(gain: Int, index: Int, inquiry: Inquiry)] = []
        for (index, open) in desk.open.enumerated() where open.count > 1 {
            var choice: (gain: Int, inquiry: Inquiry)?
            for name in desk.page {
                guard let kingdom = Kingdom.allCases.first(where: { Book.entry(name).example($0) != nil }) else { continue }
                var groups: [Likeness: Int] = [:]
                for paint in open { groups[expected(paint, asking: name), default: 0] += 1 }
                let gain = open.count * open.count - groups.values.map { $0 * $0 }.reduce(0, +)
                if gain > (choice?.gain ?? 0) { choice = (gain, Inquiry(number: name, kingdom: kingdom)) }
            }
            if let choice { best.append((choice.gain, index, choice.inquiry)) }
        }
        var result: [Inquiry?] = Array(repeating: nil, count: desk.open.count)
        for pick in best.sorted(by: { ($0.gain, $1.index) > ($1.gain, $0.index) }).prefix(share) {
            result[pick.index] = pick.inquiry
        }
        return result
    }

    func plates() -> [Plate] {
        // Every way to give the three specimens different paints; the likeliest wins.
        var best: (cost: Int, paints: [Int]) = (.max, [])
        let costs = desk.open.indices.map { index in desk.box.map { cost(of: $0, for: index) } }
        func place(_ index: Int, _ chosen: [Int], _ total: Int) {
            guard total < best.cost else { return }
            if index == costs.count {
                best = (total, chosen)
                return
            }
            for (slot, paint) in desk.box.enumerated() where !chosen.contains(paint) {
                place(index + 1, chosen + [paint], total + costs[index][slot])
            }
        }
        place(0, [], 0)
        return best.paints.map { Plate(paint: $0, name: nameOfPaint[$0] ?? $0) }
    }

    private func cost(of paint: Int, for index: Int) -> Int {
        var cost = desk.open[index].contains(paint) ? 0 : 100
        guard desk.inquiries.indices.contains(index), let inquiry = desk.inquiries[index],
            desk.answers.indices.contains(index), let answer = desk.answers[index]
        else { return cost }
        let guess = expected(paint, asking: inquiry.number)
        if guess != answer { cost += guess == .close || answer == .close ? 10 : 20 }
        return cost
    }
}

/// The cheapest way to pair rows with columns (the Hungarian method, in whole numbers).
enum Matching {
    /// For a square table of costs, the column given to each row.
    static func cheapest(_ costs: [[Int]]) -> [Int] {
        let size = costs.count
        var rowPrice = Array(repeating: 0, count: size + 1)
        var columnPrice = Array(repeating: 0, count: size + 1)
        var rowOfColumn = Array(repeating: 0, count: size + 1)
        for row in 1...max(size, 1) where size > 0 {
            var way = Array(repeating: 0, count: size + 1)
            var slack = Array(repeating: Int.max, count: size + 1)
            var used = Array(repeating: false, count: size + 1)
            var column = 0
            rowOfColumn[0] = row
            repeat {
                used[column] = true
                let current = rowOfColumn[column]
                var step = Int.max
                var next = 0
                for candidate in 1...size where !used[candidate] {
                    let cost = costs[current - 1][candidate - 1] - rowPrice[current] - columnPrice[candidate]
                    if cost < slack[candidate] {
                        slack[candidate] = cost
                        way[candidate] = column
                    }
                    if slack[candidate] < step {
                        step = slack[candidate]
                        next = candidate
                    }
                }
                for candidate in 0...size {
                    if used[candidate] {
                        rowPrice[rowOfColumn[candidate]] += step
                        columnPrice[candidate] -= step
                    } else if slack[candidate] != .max {
                        slack[candidate] -= step
                    }
                }
                column = next
            } while rowOfColumn[column] != 0
            repeat {
                let previous = way[column]
                rowOfColumn[column] = rowOfColumn[previous]
                column = previous
            } while column != 0
        }
        var result = Array(repeating: 0, count: size)
        for column in 1...max(size, 1) where size > 0 { result[rowOfColumn[column] - 1] = column - 1 }
        return result
    }
}
