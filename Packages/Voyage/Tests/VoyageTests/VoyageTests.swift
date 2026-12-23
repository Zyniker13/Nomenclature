import ColorBook
import Foundation
import Testing

@testable import Voyage

@Suite("The book")
struct BookTests {
    @Test("It has the 110 colors of 1821, with no problems")
    func complete() {
        #expect(Book.werner.problems().isEmpty)
        #expect(Book.werner.entries.count == 110)
        #expect(Set(Book.werner.entries.map(\.name)).count == 110)
        #expect(Book.werner.terms.status == .publicDomain)
        #expect(Book.entry(25).name == "Prussian Blue")
        #expect(Book.entry(25).example(.animal) == "Beauty spot on the wing of the mallard drake")
    }

    @Test("Sixty-two colors have all three examples, and every color has at least one")
    func examples() {
        let counts = Book.werner.entries.map { entry in Kingdom.allCases.count { entry.example($0) != nil } }
        #expect(counts.count { $0 == 3 } == 62)
        #expect(counts.allSatisfy { $0 >= 1 })
    }

    @Test("The first card is in the book, seaworthy, and well spread")
    func firstCard() {
        for number in Charter.firstCard {
            #expect(Book.seaworthy.contains(number))
            for other in Charter.firstCard where other != number {
                #expect(Book.point(number).distance(to: Book.point(other)) >= 1_000)
            }
        }
    }
}

@Suite("Comparisons")
struct ComparisonTests {
    // Snow White is lighter than Velvet Black; Scarlet Red is bolder than both and nearer Tile Red than Berlin Blue.
    @Test("A comparison is so, not so, or too close, by the margin")
    func verdicts() {
        let snow = Book.point(1)
        #expect(Comparison.lighter(than: 23).verdict(for: snow) == .so)
        #expect(Comparison.darker(than: 23).verdict(for: snow) == .notSo)
        #expect(Comparison.lighter(than: 1).verdict(for: snow) == .tooClose)
        #expect(Comparison.bolder(than: 1).verdict(for: Book.point(84)) == .so)
        #expect(Comparison.duller(than: 1).verdict(for: Book.point(84)) == .notSo)
        #expect(Comparison.nearer(to: 82, than: 31).verdict(for: Book.point(84)) == .so)
        #expect(Comparison.nearer(to: 31, than: 82).verdict(for: Book.point(84)) == .notSo)
    }

    @Test("The margin is exact")
    func margin() {
        let reference = Book.point(31)
        func shade(_ difference: Int) -> ColorPoint {
            ColorPoint(
                lightness: reference.lightness + difference, a: reference.a, b: reference.b, chroma: reference.chroma,
                hue: reference.hue)
        }
        #expect(Comparison.lighter(than: 31).verdict(for: shade(300)) == .so)
        #expect(Comparison.lighter(than: 31).verdict(for: shade(299)) == .tooClose)
        #expect(Comparison.lighter(than: 31).verdict(for: shade(-299)) == .tooClose)
        #expect(Comparison.lighter(than: 31).verdict(for: shade(-300)) == .notSo)
    }

    @Test("A letter keeps near ties open")
    func nearTiesStayOpen() {
        #expect(Letter([.lighter(than: 31)]).allows(Book.point(31)))
        #expect(!Letter([.lighter(than: 1)]).allows(Book.point(23)))
    }

    @Test("Every card offers four lines for each color and two for each pair")
    func all() {
        #expect(Comparison.all(from: [1, 23, 31]).count == 3 * 4 + 3 * 2)
    }
}

@Suite("Dealing")
struct DealingTests {
    @Test("Every deal is fair", arguments: [Charter.voyage, .packet])
    func fair(charter: Charter) {
        for seed in 0..<400 as Range<UInt64> {
            let voyage = Voyage(seed: seed, charter: charter)
            var known = Set(voyage.card)
            #expect(voyage.card.count == Charter.firstCard.count + charter.extraKnown)
            #expect(voyage.landfalls.map(\.box.count) == charter.boxes)
            for landfall in voyage.landfalls {
                #expect(landfall.specimens.count == Charter.specimens)
                #expect(Set(landfall.box).count == landfall.box.count)
                #expect(Set(landfall.specimens).isSubset(of: landfall.box))
                #expect(known.isDisjoint(with: landfall.box))
                #expect(Book.ashore.isDisjoint(with: landfall.box))
                for one in landfall.box {
                    for other in landfall.box where other != one {
                        #expect(Book.point(one).distance(to: Book.point(other)) >= Voyage.leastGap)
                    }
                }
                known.formUnion(landfall.specimens)
            }
        }
    }

    @Test("Something true can always be written about every specimen")
    func alwaysSomethingToWrite() {
        for seed in 0..<400 as Range<UInt64> {
            let voyage = Voyage(seed: seed)
            for specimen in voyage.landfalls.flatMap(\.specimens) {
                let lines = Comparison.all(from: voyage.card).filter { $0.verdict(for: Book.point(specimen)) == .so }
                #expect(lines.count >= Letter.limit)
            }
        }
    }

    @Test("The same seed deals the same voyage on every device")
    func deterministic() {
        #expect(Voyage(seed: 7) == Voyage(seed: 7))
        #expect(Voyage(seed: 7) != Voyage(seed: 8))
        // Saved and shared voyages depend on this deal. Changing it needs a new kind of charter, not a new number here.
        #expect(Voyage(seed: 1821).landfalls.map(\.specimens) == Self.golden)
    }

    static let golden = [[87, 83, 92], [37, 110, 70], [32, 25, 108], [107, 77, 67], [44, 62, 64]]
}

@Suite("Playing")
struct PlayTests {
    /// The first true lines for each specimen.
    func letters(_ voyage: Voyage, lines: Int = 3) -> [Letter] {
        voyage.landfall.specimens.map { specimen in
            Letter(
                Array(
                    Comparison.all(from: voyage.card).filter { $0.verdict(for: Book.point(specimen)) == .so }
                        .prefix(lines)))
        }
    }

    func perfectPlates(_ voyage: Voyage) -> [Plate] { voyage.landfall.specimens.map { Plate(paint: $0, name: $0) } }

    func inquiry(_ voyage: Voyage) -> Inquiry {
        let number = voyage.landfall.page[0]
        let kingdom = Kingdom.allCases.first { Book.entry(number).example($0) != nil }
        return Inquiry(number: number, kingdom: kingdom ?? .animal)
    }

    @Test("A perfect voyage runs from the first letter to home and scores the most there is")
    func perfectVoyage() throws {
        var voyage = Voyage(seed: 3)
        for stop in 0..<5 {
            #expect(voyage.stop == stop && voyage.turn == .collector)
            let known = voyage.card
            try voyage.make(.send(letters(voyage)))
            #expect(voyage.turn == .curator)
            try voyage.make(.ask([nil, nil, nil]))
            #expect(voyage.phase == .printing)
            try voyage.make(.print(perfectPlates(voyage)))
            #expect(voyage.card == known + voyage.landfall.specimens)
            #expect(voyage.turn == nil)
            try voyage.make(.sailOn)
        }
        #expect(voyage.phase == .home)
        #expect(voyage.score == voyage.charter.bestScore)
        #expect(voyage.standing == .medalist)
        #expect(throws: MoveProblem.notNow) { try voyage.make(.sailOn) }
    }

    @Test("A question costs a stamp and brings the turn back to the Collector")
    func questions() throws {
        var voyage = Voyage(seed: 3)
        try voyage.make(.send(letters(voyage)))
        try voyage.make(.ask([nil, inquiry(voyage), nil]))
        #expect(voyage.stamps == Charter.voyage.stamps - 1)
        #expect(voyage.phase == .answering && voyage.turn == .collector)
        #expect(throws: MoveProblem.wrongCount) { try voyage.make(.answer([.same, nil, nil])) }
        #expect(throws: MoveProblem.wrongCount) { try voyage.make(.answer([nil, nil, nil])) }
        try voyage.make(.answer([nil, .close, nil]))
        #expect(voyage.landfall.answers == [nil, .close, nil])
        #expect(voyage.phase == .printing)
    }

    @Test("A drawer without stamps sends no questions")
    func noStamps() throws {
        var voyage = Voyage(seed: 3, charter: .packet)
        try voyage.make(.send(letters(voyage)))
        let question = inquiry(voyage)
        #expect(throws: MoveProblem.notEnoughStamps) { try voyage.make(.ask([question, question, question])) }
        #expect(voyage.stamps == Charter.packet.stamps && voyage.phase == .asking)
    }

    @Test("Letters are refused for each reason, and a refusal changes nothing")
    func badLetters() throws {
        var voyage = Voyage(seed: 3)
        let good = letters(voyage)
        let before = voyage
        let specimen = Book.point(voyage.landfall.specimens[1])
        let untrue = try #require(Comparison.all(from: voyage.card).first { $0.verdict(for: specimen) == .notSo })
        let close = try #require(Comparison.all(from: voyage.card).first { $0.verdict(for: specimen) == .tooClose })
        let offCard = try #require(Book.numbers.first { !voyage.card.contains($0) })
        func refusal(_ letter: Letter) -> MoveProblem? {
            do throws(MoveProblem) {
                try voyage.make(.send([good[0], letter, good[2]]))
                return nil
            } catch { return error }
        }
        #expect(refusal(Letter([])) == .emptyLetter(specimen: 1))
        #expect(refusal(Letter(good[1].comparisons + [untrue])) == .letterTooLong(specimen: 1))
        #expect(refusal(Letter([good[1].comparisons[0], good[1].comparisons[0]])) == .repeatedComparison(specimen: 1))
        #expect(refusal(Letter([.lighter(than: offCard)])) == .notOnTheCard(specimen: 1))
        #expect(refusal(Letter([.nearer(to: 1, than: 1)])) == .notOnTheCard(specimen: 1))
        #expect(refusal(Letter([untrue])) == .notSo(specimen: 1, untrue))
        #expect(refusal(Letter([close])) == .tooClose(specimen: 1, close))
        #expect(throws: MoveProblem.wrongCount) { try voyage.make(.send(Array(good.prefix(2)))) }
        #expect(voyage == before)
    }

    @Test("Questions and plates must come from the box, and nothing is used twice")
    func badQuestionsAndPlates() throws {
        var voyage = Voyage(seed: 3)
        try voyage.make(.send(letters(voyage)))
        #expect(throws: MoveProblem.notOnThePage(specimen: 0)) {
            try voyage.make(.ask([Inquiry(number: 1, kingdom: .animal), nil, nil]))
        }
        #expect(throws: MoveProblem.notNow) { try voyage.make(.print(perfectPlates(voyage))) }
        try voyage.make(.ask([nil, nil, nil]))
        var plates = perfectPlates(voyage)
        plates[2] = Plate(paint: 1, name: plates[2].name)
        #expect(throws: MoveProblem.notInTheBox(specimen: 2)) { try voyage.make(.print(plates)) }
        plates[2] = Plate(paint: plates[0].paint, name: plates[2].name)
        #expect(throws: MoveProblem.usedTwice) { try voyage.make(.print(plates)) }
    }

    @Test("A question needs an example that the book gives")
    func missingExample() throws {
        for seed in 0..<50 as Range<UInt64> {
            var voyage = Voyage(seed: seed)
            for number in voyage.landfall.box {
                guard let missing = Kingdom.allCases.first(where: { Book.entry(number).example($0) == nil }) else { continue }
                try voyage.make(.send(letters(voyage)))
                #expect(throws: MoveProblem.noSuchExample(specimen: 0)) {
                    try voyage.make(.ask([Inquiry(number: number, kingdom: missing), nil, nil]))
                }
                return
            }
        }
        Issue.record("no voyage had a color without an example")
    }

    @Test("The paint, the name, and both together score separately")
    func scoring() throws {
        var voyage = Voyage(seed: 3)
        try voyage.make(.send(letters(voyage)))
        try voyage.make(.ask([nil, nil, nil]))
        let specimens = voyage.landfall.specimens
        let spare = voyage.landfall.box.filter { !specimens.contains($0) }
        try voyage.make(
            .print([
                Plate(paint: specimens[0], name: specimens[0]), Plate(paint: specimens[1], name: spare[0]),
                Plate(paint: spare[1], name: spare[2]),
            ]))
        #expect(voyage.marks(at: 0).map(\.points) == [3, 1, 0])
        #expect(voyage.platePoints == 4)
        #expect(voyage.score == 4)
    }

    @Test("The true paint is never ruled out by a letter that was allowed")
    func lettersNeverLie() throws {
        for seed in 0..<100 as Range<UInt64> {
            var voyage = Voyage(seed: seed)
            try voyage.make(.send(letters(voyage)))
            for (index, specimen) in voyage.landfall.specimens.enumerated() {
                #expect(voyage.openPaints(for: index).contains(specimen))
            }
        }
    }

    @Test("An honest answer goes by distance")
    func honestAnswers() {
        #expect(Likeness.honest(for: 25, about: Inquiry(number: 25, kingdom: .animal)) == .same)
        #expect(Likeness.honest(for: 30, about: Inquiry(number: 31, kingdom: .animal)) != .farOff)
        #expect(Likeness.honest(for: 25, about: Inquiry(number: 66, kingdom: .animal)) == .farOff)
    }

    @Test("A voyage survives being saved at every step")
    func codable() throws {
        var voyage = Voyage(seed: 5)
        func saved() throws -> Voyage { try JSONDecoder().decode(Voyage.self, from: JSONEncoder().encode(voyage)) }
        #expect(try saved() == voyage)
        try voyage.make(.send(letters(voyage)))
        try voyage.make(.ask([inquiry(voyage), nil, nil]))
        #expect(try saved() == voyage)
        try voyage.make(.answer([.farOff, nil, nil]))
        try voyage.make(.print(perfectPlates(voyage)))
        #expect(try saved() == voyage)
    }
}
