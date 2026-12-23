import Foundation
import Partners
import Testing
import Voyage

@testable import Desk

/// Plays the player's seat with a bot's moves, turned into deeds. `also` hears each deed that was done.
func playTurn(_ sailing: inout Sailing, also: (Deed) -> Void = { _ in }) throws {
    let move = try #require(Partner.move(in: sailing.voyage, as: sailing.seat, skill: .seasoned))
    func perform(_ deed: Deed) throws {
        try sailing.perform(deed)
        also(deed)
    }
    for index in 0..<Charter.specimens {
        try perform(.look(at: index))
        switch move {
        case .send(let letters): for line in letters[index].comparisons { for deed in deeds(for: line) { try perform(deed) } }
        case .ask(let inquiries): if let inquiry = inquiries[index] { try perform(.ask(inquiry)) }
        case .answer(let answers): if let answer = answers[index] { try perform(.answer(answer)) }
        case .print(let plates):
            try perform(.paint(plates[index].paint))
            try perform(.name(plates[index].name))
        case .sailOn: break
        }
    }
    try perform(.commit)
}

func deeds(for line: Comparison) -> [Deed] {
    let relation: Relation =
        switch line {
        case .lighter: .lighter
        case .darker: .darker
        case .bolder: .bolder
        case .duller: .duller
        case .nearer: .nearer
        }
    return [.relation(relation)] + line.references.map(Deed.reference)
}

func write(_ line: Comparison, in sailing: inout Sailing) throws {
    for deed in deeds(for: line) { try sailing.perform(deed) }
}

@Suite("Sailing")
struct SailingTests {
    @Test("A player can sail a whole voyage with a bot from either seat", arguments: Role.allCases)
    func solo(seat: Role) throws {
        var sailing = Sailing(voyage: Voyage(seed: 11), company: .bot(playerSits: seat, .able))
        while sailing.voyage.phase != .home {
            #expect(sailing.seat == seat)
            if sailing.isBotsTurn {
                sailing.letPartnerMove()
            } else if sailing.isPlayersTurn {
                try playTurn(&sailing)
            } else {
                try sailing.perform(.sailOn)
                #expect(sailing.draft == Draft())
            }
        }
        #expect(sailing.voyage.landfalls.allSatisfy { $0.plates.count == Charter.specimens })
    }

    @Test("In the same room the device is passed at every change of turn, and nothing can be done while it is")
    func sameRoom() throws {
        var sailing = Sailing(voyage: Voyage(seed: 12), company: .sameRoom)
        #expect(sailing.isBeingPassed && sailing.seat == .collector)
        var passes = 0
        while sailing.voyage.phase != .home {
            #expect(!sailing.isBotsTurn)
            if sailing.isBeingPassed {
                #expect(throws: DeskProblem.notNow) { try sailing.perform(.look(at: 1)) }
                sailing.takeOver()
                passes += 1
            } else if sailing.isPlayersTurn {
                try playTurn(&sailing)
            } else {
                try sailing.perform(.sailOn)
            }
        }
        // To the first Collector, then twice or four times a stop.
        #expect(passes >= 10)
    }

    @Test("A far partner's moves arrive, and an old game's do not")
    func far() throws {
        var here = Sailing(voyage: Voyage(seed: 13), company: .far(playerSits: .collector))
        var there = Sailing(voyage: Voyage(seed: 13), company: .far(playerSits: .curator))
        #expect(!there.isPlayersTurn && !there.isBotsTurn)
        try playTurn(&here)
        there.receive(here.voyage)
        #expect(there.isPlayersTurn)
        #expect(there.voyage == here.voyage)
        there.receive(Voyage(seed: 14))
        #expect(there.voyage == here.voyage)
    }

    @Test("A saved game resumes in the middle of a letter")
    func resumes() throws {
        var sailing = Sailing(voyage: Voyage(seed: 11), company: .bot(playerSits: .collector, .able))
        try sailing.perform(.relation(.nearer))
        try sailing.perform(.reference(1))
        let copy = try JSONDecoder().decode(Sailing.self, from: JSONEncoder().encode(sailing))
        #expect(copy == sailing)
    }
}

@Suite("Drafts")
struct DraftTests {
    var collector = Sailing(
        voyage: Voyage(lesson: [([86, 50, 70], [38, 105]), ([25, 78, 61], [55, 90])]),
        company: .bot(playerSits: .collector, .able))

    @Test("Untrue and too-close lines are refused, and the pen stays down so another color can be tried")
    mutating func refusals() throws {
        try collector.perform(.relation(.darker))
        #expect(throws: DeskProblem.notSo(.darker(than: 23))) { try collector.perform(.reference(23)) }
        #expect(collector.draft.relation == .darker)
        try collector.perform(.reference(1))
        #expect(collector.draft.lines[0] == [.darker(than: 1)])
        #expect(collector.draft.relation == nil)
        // Aurora Red is only a little nearer Scarlet than Berlin.
        try collector.perform(.relation(.nearer))
        try collector.perform(.reference(84))
        #expect(throws: DeskProblem.tooClose(.nearer(to: 84, than: 31))) { try collector.perform(.reference(31)) }
        #expect(throws: DeskProblem.sameReference) { try collector.perform(.reference(84)) }
    }

    @Test("A letter holds three different lines, and one can be taken out")
    mutating func letterLimit() throws {
        for line in [Comparison.darker(than: 1), .lighter(than: 23), .bolder(than: 1)] { try write(line, in: &collector) }
        #expect(throws: DeskProblem.letterFull) { try collector.perform(.relation(.lighter)) }
        try collector.perform(.removeLine(1))
        #expect(collector.draft.lines[0] == [.darker(than: 1), .bolder(than: 1)])
        try collector.perform(.relation(.darker))
        #expect(throws: DeskProblem.alreadySaid) { try collector.perform(.reference(1)) }
        #expect(!collector.canCommit)
        #expect(throws: DeskProblem.unfinished) { try collector.perform(.commit) }
    }

    @Test("The Curator's choices move between specimens, and questions stop when the stamps do")
    func curatorChoices() throws {
        var sailing = Sailing(voyage: Guide.voyage(), company: .bot(playerSits: .curator, .able))
        #expect(throws: DeskProblem.notNow) { try sailing.perform(.paint(25)) }
        sailing.letPartnerMove()
        try sailing.perform(.paint(25))
        try sailing.perform(.look(at: 1))
        try sailing.perform(.paint(25))
        #expect(sailing.draft.paints == [nil, 25, nil])
        try sailing.perform(.paint(25))
        #expect(sailing.draft.paints == [nil, nil, nil])
        #expect(throws: DeskProblem.notNow) { try sailing.perform(.paint(1)) }
        try sailing.perform(.crossOut(55))
        #expect(sailing.draft.crossedOut == [[], [55], []])
        let inquiry = Inquiry(number: 55, kingdom: .animal)
        try sailing.perform(.ask(inquiry))
        try sailing.perform(.look(at: 0))
        try sailing.perform(.ask(inquiry))
        try sailing.perform(.look(at: 2))
        #expect(throws: DeskProblem.noStamps) { try sailing.perform(.ask(inquiry)) }
        try sailing.perform(.look(at: 0))
        try sailing.perform(.ask(inquiry))
        #expect(sailing.draft.inquiries == [nil, inquiry, nil])
        try sailing.perform(.commit)
        #expect(sailing.voyage.stamps == 1)
        // Choices made while asking are still there for printing.
        #expect(sailing.draft.crossedOut[1] == [55])
    }
}

@Suite("Phrases")
struct PhraseTests {
    @Test("A letter reads as a sentence")
    func letter() {
        let letter = Letter([.darker(than: 103), .duller(than: 54), .nearer(to: 54, than: 31)])
        #expect(
            Phrases.letter(letter, card: Charter.firstCard)
                == "It is darker than the Chestnut, duller than the Grass, and nearer the Grass than the Berlin.")
        #expect(Phrases.letter(Letter([.lighter(than: 1)]), card: [1]) == "It is lighter than the Snow.")
        #expect(
            Phrases.letter(Letter([.lighter(than: 31), .bolder(than: 1)]), card: [1, 31])
                == "It is lighter than the Berlin and bolder than the Snow.")
        for letter in [letter, Letter([.nearer(to: 1, than: 23), .darker(than: 1)])] {
            let text = Phrases.pieces(letter, card: Charter.firstCard).map { piece in
                switch piece {
                case .words(let words): words
                case .color(_, let name): name
                }
            }
            #expect(text.joined() == Phrases.letter(letter, card: Charter.firstCard) && text.count > 4)
        }
    }

    @Test("Names that are only color words are given whole, so no two on a card are called the same")
    func shortNames() {
        #expect(Phrases.short(25, among: [25, 31]) == "Prussian")
        #expect(Phrases.short(14, among: [14]) == "Bluish Grey")
        for seed in 0..<200 as Range<UInt64> {
            let voyage = Voyage(seed: seed)
            let card = voyage.card + voyage.landfalls.flatMap(\.specimens)
            #expect(Set(card.map { Phrases.short($0, among: card) }).count == card.count)
        }
    }
}

@Suite("The guide")
struct GuideTests {
    /// Plays the guide as it asks, checking that each step takes only its own deed.
    @Test("It can be followed from start to finish, and refuses everything else")
    func follows() throws {
        var sailing = Sailing.guided()
        var steps = 0
        while let guide = sailing.guide, !guide.isFinished {
            steps += 1
            try #require(steps < 60)
            sailing.letPartnerMove()
            switch guide.step.task {
            case .read:
                #expect(throws: DeskProblem.guide(guide.step.wish)) { try sailing.perform(.look(at: 1)) }
                sailing.continueGuide()
            case .exactly(let deed):
                for other in [Deed.look(at: 2), .paint(61), .name(61), .relation(.lighter), .reference(23)] where other != deed {
                    #expect(throws: DeskProblem.guide(guide.step.wish)) { try sailing.perform(other) }
                }
                try sailing.perform(deed)
            case .freely:
                for index in 0..<Charter.specimens {
                    try sailing.perform(.look(at: index))
                    try playFreely(index, in: &sailing)
                }
                try sailing.perform(.commit)
            }
            #expect(sailing.guide?.position == guide.position + 1)
        }
        sailing.letPartnerMove()
        #expect(sailing.voyage.phase == .unveiled && sailing.voyage.stop == 1)
        #expect(sailing.voyage.marks(at: 0).map(\.points) == [3, 3, 3])
    }

    func playFreely(_ index: Int, in sailing: inout Sailing) throws {
        let landfall = sailing.voyage.landfall
        switch sailing.voyage.phase {
        case .printing where sailing.draft.paints[index] == nil:
            // The letter alone settles these.
            let open = sailing.voyage.openPaints(for: index)
            #expect(open == [landfall.specimens[index]])
            try sailing.perform(.paint(open[0]))
            try sailing.perform(.name(open[0]))
        case .writing where sailing.draft.lines[index].isEmpty: try write(.darker(than: 1), in: &sailing)
        case .answering where landfall.inquiries[index] != nil: try sailing.perform(.answer(.same))
        default: break
        }
    }

    @Test("What the script says about the colors is true")
    func scriptIsTrue() throws {
        var voyage = Guide.voyage()
        try voyage.make(try #require(Guide.partnerMove(in: voyage)))
        #expect(Set(voyage.openPaints(for: 0)) == [25, 55])
        #expect(Book.entry(55).name == "Duck Green" && Book.entry(55).example(.animal) == "Neck of the mallard")
        #expect(Book.entry(25).name == "Prussian Blue" && Book.entry(103).name == "Chestnut Brown")
        #expect(Likeness.honest(for: 25, about: Inquiry(number: 55, kingdom: .animal)) == .farOff)
        #expect(Phrases.short(84, among: voyage.card) == "Scarlet" && Phrases.short(1, among: voyage.card) == "Snow")
        #expect(Guide.steps.allSatisfy { !$0.text.isEmpty && !$0.wish.isEmpty })
    }
}

@Suite("The logbook")
struct LogbookTests {
    let today = Day(year: 2026, month: 12, day: 23)

    func finished(_ seed: UInt64, _ charter: Charter) throws -> Sailing {
        var sailing = Sailing(voyage: Voyage(seed: seed, charter: charter), company: .bot(playerSits: .curator, .able))
        while sailing.voyage.phase != .home {
            sailing.letPartnerMove()
            if sailing.isPlayersTurn {
                try playTurn(&sailing)
            } else if sailing.voyage.turn == nil {
                try sailing.perform(.sailOn)
            }
        }
        return sailing
    }

    @Test("A finished game goes into the journal once and inks its colors")
    func journal() throws {
        var logbook = Logbook()
        #expect(logbook.inked.count == 8)
        let sailing = try finished(20, .voyage)
        logbook.keep(sailing, on: today)
        logbook.keep(sailing, on: today)
        #expect(logbook.journal.count == 1 && logbook.current == nil)
        #expect(logbook.journal[0].prints.count == 15)
        #expect(logbook.inked.count == 8 + 15)
        #expect(logbook.best(.voyage) == sailing.voyage.score)
    }

    @Test("Only the first try at a day's packet counts, and the same day is the same packet for everyone")
    func packets() throws {
        var logbook = Logbook()
        let first = try finished(today.packetSeed, .packet)
        logbook.keep(first, on: today)
        logbook.keep(try finished(5, .packet), on: today)
        // The same colors finished later, with other choices, are not a second result.
        #expect(logbook.packet(on: today)?.score == first.voyage.score)
        #expect(logbook.packet(on: Day(year: 2026, month: 12, day: 24)) == nil)
        #expect(today.text == "2026-12-23")
        // Everyone's packet depends on this number.
        #expect(today.packetSeed == 5_231_982_422_517_259_339)
        #expect(today.packetSeed != Day(year: 2026, month: 12, day: 24).packetSeed)
    }

    @Test("The guide leaves no trace in the journal, the book, or the saved game")
    func guideIsNotKept() {
        var logbook = Logbook()
        #expect(logbook.needsGuide)
        let game = Sailing(voyage: Voyage(seed: 1), company: .sameRoom)
        logbook.keep(game, on: today)
        logbook.keep(.guided(), on: today)
        #expect(logbook.current == game && !logbook.needsGuide)
        #expect(logbook.journal.isEmpty)
    }

    @Test("A logbook file round-trips, and one that can't be read is set aside")
    func file() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(
            "logbook-test-\(ProcessInfo.processInfo.processIdentifier)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = LogbookFile(url: folder.appendingPathComponent("logbook.json"))
        #expect(file.read() == Logbook())
        var logbook = Logbook()
        logbook.preferences.describesColors = true
        logbook.hasFinishedGuide = true
        logbook.keep(Sailing(voyage: Voyage(seed: 2), company: .sameRoom), on: today)
        try file.write(logbook)
        #expect(file.read() == logbook)
        try Data("not a logbook".utf8).write(to: file.url)
        #expect(file.read() == Logbook())
        #expect(FileManager.default.fileExists(atPath: file.url.path + ".unreadable"))
    }

    @Test("An older or partly unreadable logbook keeps what it can")
    func olderFile() throws {
        let text =
            #"{"hasFinishedGuide": true, "inked": [1, 25], "current": {"from": "another version"}, "preferences": {"sound": false}}"#
        let logbook = try JSONDecoder().decode(Logbook.self, from: Data(text.utf8))
        #expect(logbook.hasFinishedGuide && logbook.inked == [1, 25] && logbook.current == nil)
        #expect(!logbook.preferences.sound && logbook.preferences.haptics && logbook.preferences.skill == .able)
    }

    @Test("A day is the player's own")
    func day() throws {
        let moment = Date(timeIntervalSince1970: 1_798_000_000)  // 2026-12-23 04:26:40 UTC
        #expect(Day(moment, in: try #require(TimeZone(identifier: "UTC"))).text == "2026-12-23")
        #expect(Day(moment, in: try #require(TimeZone(identifier: "America/New_York"))).text == "2026-12-22")
    }
}
