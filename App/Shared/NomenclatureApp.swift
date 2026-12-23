import Desk
import SwiftUI

@main
struct NomenclatureApp: App {
    @State private var game = Launch.game()

    var body: some Scene {
        #if os(macOS)
            Window("Nomenclature", id: "main") { root }
                .defaultSize(width: 1_000, height: 680)
        #else
            WindowGroup { root }
        #endif
    }

    private var root: some View {
        RootView(game: game)
            #if os(macOS)
                .frame(minWidth: 480, minHeight: 600)
            #endif
            .preferredColorScheme(Launch.test == "words" ? .dark : nil)
            .launchAgeCheck()
    }
}

/// How this launch begins. UI tests choose with an environment variable; everyone else gets their own logbook.
@MainActor
enum Launch {
    /// "new" for someone who has never played, or "menu" for someone who has finished the guide.
    /// "words" is the same, in dark appearance, with colors described in words and ruled-out paints marked.
    static let test = ProcessInfo.processInfo.environment["NOMENCLATURE_TEST"]

    static func game() -> Game {
        guard let test else {
            return Game(file: LogbookFile(url: URL.applicationSupportDirectory.appending(path: "Nomenclature/logbook.json")))
        }
        let file = LogbookFile(url: URL.temporaryDirectory.appending(path: "nomenclature-test-\(UUID().uuidString)/logbook.json"))
        if test != "new" {
            var logbook = Logbook()
            logbook.hasFinishedGuide = true
            logbook.preferences.describesColors = test == "words"
            logbook.preferences.marksRuledOutPaints = test == "words"
            try? file.write(logbook)
        }
        return Game(file: file, newSeed: { 1_821 })
    }

    /// How long a bot takes, so that its move can be followed.
    static let partnerDelay: Duration = test == nil ? .milliseconds(1_100) : .milliseconds(50)
}

/// Home, or the game on the table.
struct RootView: View {
    let game: Game
    @State private var sounds = Sounds()

    var body: some View {
        ZStack {
            Palette.ground.ignoresSafeArea()
            if let sailing = game.sailing {
                table(sailing)
            } else {
                HomeView(game: game)
            }
        }
        .tint(Palette.ink)
        .foregroundStyle(Palette.ink)
        .environment(\.describesColors, game.preferences.describesColors)
        .task {
            await LaunchAgeCheck.shared.waitUntilFinished()
            game.openGuideIfNeeded()
        }
        .onChange(of: game.cues) {
            if game.preferences.sound { sounds.play(game.cue) }
        }
        .sensoryFeedback(trigger: game.cues) {
            guard game.preferences.haptics else { return nil }
            return switch game.cue {
            case .pen: .selection
            case .refused: .warning
            case .posted: .impact
            case .unveiled, .triumph: .success
            }
        }
    }

    @ViewBuilder
    private func table(_ sailing: Sailing) -> some View {
        if sailing.isBeingPassed {
            PassView(game: game, sailing: sailing)
        } else if sailing.voyage.phase == .home {
            HomecomingView(entry: JournalEntry(sailing, on: game.today)) { game.leave() }
        } else {
            DeskView(game: game, sailing: sailing)
                .task(id: sailing.isBotsTurn ? sailing.voyage : nil) {
                    guard sailing.isBotsTurn else { return }
                    try? await Task.sleep(for: Launch.partnerDelay)
                    if !Task.isCancelled { game.letPartnerMove() }
                }
        }
    }
}
