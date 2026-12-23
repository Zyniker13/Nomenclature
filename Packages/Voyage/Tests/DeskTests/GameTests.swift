import Foundation
import Testing
import Voyage

@testable import Desk

@MainActor
@Suite("The game")
struct GameTests {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let noon = Date(timeIntervalSince1970: 1_798_027_200)
    var file: LogbookFile { LogbookFile(url: folder.appendingPathComponent("logbook.json")) }

    func game(later: TimeInterval = 0) -> Game { Game(file: file, now: { noon + later }, newSeed: { 77 }) }

    /// Plays whatever is on the table to its end, as both sides of the desk.
    func playOut(_ game: Game) throws {
        while var sailing = game.sailing, sailing.voyage.phase != .home {
            if sailing.isBeingPassed {
                game.takeOver()
            } else if sailing.isBotsTurn {
                game.letPartnerMove()
            } else if sailing.voyage.turn == nil {
                game.perform(.sailOn)
            } else {
                let before = sailing
                try playTurn(&sailing)
                #expect(sailing != before)
                try replayTurn(game)
            }
            #expect(game.notice == nil)
        }
    }

    private func replayTurn(_ game: Game) throws {
        var copy = try #require(game.sailing)
        try playTurn(&copy) { game.perform($0) }
    }

    @Test("A new player goes into the guide, can't leave it, and isn't sent there again")
    func firstRun() {
        let game = game()
        #expect(game.sailing == nil)
        game.openGuideIfNeeded()
        #expect(game.sailing?.company == .guide && !game.mayLeave)
        game.leave()
        #expect(game.sailing != nil)
        var steps = 0
        while game.sailing != nil, steps < 100 {
            steps += 1
            follow(game)
        }
        #expect(game.sailing == nil && game.logbook.hasFinishedGuide)
        let again = self.game()
        again.openGuideIfNeeded()
        #expect(again.sailing == nil)
        again.startGuide()
        #expect(again.mayLeave)
        again.leave()
        #expect(again.sailing == nil)
        try? FileManager.default.removeItem(at: folder)
    }

    private func follow(_ game: Game) {
        guard let step = game.guideStep else { return game.letPartnerMove() }
        switch step.task {
        case .read: game.continueGuide()
        case .exactly(let deed): game.perform(deed)
        case .freely:
            guard let voyage = game.sailing?.voyage else { return }
            for index in 0..<Charter.specimens {
                game.perform(.look(at: index))
                let specimen = voyage.landfall.specimens[index]
                switch voyage.phase {
                case .printing where index > 0:
                    game.perform(.paint(specimen))
                    game.perform(.name(specimen))
                case .writing where index > 0:
                    game.perform(.relation(.darker))
                    game.perform(.reference(1))
                case .answering where voyage.landfall.inquiries[index] != nil: game.perform(.answer(.same))
                default: break
                }
            }
            game.perform(.commit)
        }
    }

    @Test("Someone who has played before isn't made to take the guide")
    func hasPlayed() {
        game().startTogether()
        let game = game()
        game.openGuideIfNeeded()
        #expect(game.sailing == nil)
        game.resume()
        #expect(game.sailing?.voyage == Voyage(seed: 77) && game.sailing?.isBeingPassed == true)
        try? FileManager.default.removeItem(at: folder)
    }

    @Test("Starting a voyage leaves the day's open packet where it was, and a finished packet can't be opened again")
    func packet() throws {
        let game = game()
        game.openPacket()
        game.letPartnerMove()
        let open = game.sailing
        game.startAlone(as: .collector)
        game.leave()
        game.openPacket()
        #expect(game.sailing == open)
        try playOut(game)
        #expect(game.logbook.packet(on: game.today) != nil)
        #expect(game.logbook.current?.seat == .collector)
        game.leave()
        game.openPacket()
        #expect(game.sailing == nil)
        let tomorrow = self.game(later: 86_400)
        tomorrow.openPacket()
        #expect(tomorrow.sailing != nil && tomorrow.sailing?.voyage != open?.voyage)
        try? FileManager.default.removeItem(at: folder)
    }

    @Test("A refusal says why, and the next good deed clears it")
    func notices() {
        let game = game()
        game.startAlone(as: .collector)
        game.perform(.commit)
        #expect(game.notice == "Finish all three specimens first." && game.cue == .refused)
        game.perform(.relation(.lighter))
        #expect(game.notice == nil && game.cue == .pen && game.cues == 2)
        try? FileManager.default.removeItem(at: folder)
    }

    @Test("A logbook that can't be written is reported, and play goes on")
    func unsaved() throws {
        // A file stands where the folder should be.
        try Data().write(to: folder)
        let game = game()
        game.startTogether()
        #expect(game.isUnsaved && game.sailing != nil)
        try FileManager.default.removeItem(at: folder)
        game.takeOver()
        #expect(!game.isUnsaved)
        try? FileManager.default.removeItem(at: folder)
    }

    @Test("Every motif can be drawn, inside its box, and one landfall never shows the same motif twice")
    func motifs() throws {
        for motif in Motif.allCases {
            #expect(try #require(PenStroke.path(motif.silhouette)).last == .close)
            #expect(PenStroke.path(motif.detail) != nil)
            let numbers = (motif.silhouette + " " + motif.detail).split(separator: " ").compactMap { Double($0) }
            #expect(numbers.allSatisfy { (0...100).contains($0) })
        }
        for stop in 0..<5 { #expect(Set((0..<3).map { Motif.at(stop: stop, index: $0) }).count == 3) }
        #expect(PenStroke.path("M 1") == nil && PenStroke.path("Q 1 2") == nil && PenStroke.path("") == nil)
    }

    @Test("Every sound is a sound WAV file that starts and ends in silence", arguments: Cue.allCases)
    func tones(cue: Cue) {
        let wave = Tones.wave(for: cue)
        #expect(wave.prefix(4) == Data("RIFF".utf8))
        #expect(wave[4..<8].reversed().reduce(0) { $0 << 8 | Int($1) } == wave.count - 8)
        #expect(wave[44..<46] == Data([0, 0]))
        #expect(abs(Int(Int16(bitPattern: UInt16(wave[wave.count - 2]) | UInt16(wave[wave.count - 1]) << 8))) < 200)
    }
}
