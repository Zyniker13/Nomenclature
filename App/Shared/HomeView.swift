import Desk
import SwiftUI
import Voyage

/// Where every game starts.
struct HomeView: View {
    let game: Game
    let online: Online
    @State private var shown: Shelf?
    @State private var waiting: Beginning?

    /// The things to read, each on a page of its own.
    enum Shelf: String, Identifiable, CaseIterable {
        case book, journal, settings
        var id: Self { self }

        var title: String {
            switch self {
            case .book: "The Book"
            case .journal: "Journal"
            case .settings: "Settings"
            }
        }

        var symbol: String {
            switch self {
            case .book: "book.closed"
            case .journal: "text.book.closed"
            case .settings: "gearshape"
            }
        }
    }

    /// The ways to begin a voyage.
    enum Beginning: Hashable {
        case alone(Role), together
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                title
                if let current = game.logbook.current { continueButton(current) }
                packet
                section("Sail with a partner") {
                    beginning(.alone(.curator), "Be the Curator", "Work out each color from your partner’s letters.", "curator")
                    beginning(.alone(.collector), "Be the Collector", "Describe the colors that only you can see.", "collector")
                    beginning(.together, "Two at This Device", "Pass it between you, one desk each.", "together")
                }
                FarSection(online: online)
                section("On the shelf") {
                    ForEach(Shelf.allCases) { shelf in
                        Button {
                            shown = shelf
                        } label: {
                            row(shelf.title, detail: detail(shelf), symbol: shelf.symbol)
                        }
                        .buttonStyle(StillButtonStyle())
                        .accessibilityIdentifier("shelf-\(shelf.rawValue)")
                    }
                }
                if game.isUnsaved {
                    Label(
                        "Your last change couldn’t be saved. Check that this device has room.",
                        systemImage: "exclamationmark.triangle"
                    )
                    .font(.subheadline)
                }
            }
            .padding(24)
            .frame(maxWidth: 620)
            .frame(maxWidth: .infinity)
        }
        .sheet(item: $shown) { shelf in
            ShelfView(shelf: shelf, game: game)
        }
        .confirmationDialog(
            "Begin a new voyage?",
            isPresented: Binding {
                waiting != nil
            } set: {
                if !$0 { waiting = nil }
            },
            titleVisibility: .visible, presenting: waiting
        ) { beginning in
            Button("Begin a New Voyage", role: .destructive) { begin(beginning) }
            Button("Keep the One in Progress", role: .cancel) {}
        } message: { _ in
            Text("The voyage in progress will be lost.")
        }
    }

    private var title: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 0) {
                ForEach(Charter.firstCard, id: \.self) { Rectangle().fill(Palette.paint($0)) }
            }
            .frame(height: 44)
            .padding(5)
            .background(Palette.mat)
            .accessibilityHidden(true)
            Text("Nomenclature")
                .font(.system(.largeTitle, design: .serif).weight(.bold))
                .accessibilityAddTraits(.isHeader)
            Text("One of you sees the color. The other has its name.").font(.letter).foregroundStyle(Palette.quiet)
        }
    }

    // MARK: - The day's packet

    @ViewBuilder
    private var packet: some View {
        let result = game.logbook.packet(on: game.today)
        Button {
            game.openPacket()
        } label: {
            row(
                "Today’s Packet",
                detail: result.map { "You scored \($0.score) of \($0.best). There is another tomorrow." }
                    ?? (game.logbook.openPacket(on: game.today) == nil
                        ? "Three colors, the same for everyone today. You get one try." : "Opened, and waiting for you."),
                symbol: result == nil ? "shippingbox" : "checkmark.seal")
        }
        .buttonStyle(StillButtonStyle())
        .disabled(result != nil)
        .accessibilityIdentifier("packet")
    }

    // MARK: - Voyages

    private func continueButton(_ sailing: Sailing) -> some View {
        Button {
            game.resume()
        } label: {
            VStack(spacing: 2) {
                Text("Continue Your Voyage")
                Text("\(Phrases.stop(sailing.voyage.stop)), \(Phrases.points(sailing.voyage.score))")
                    .font(.subheadline)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(InkButtonStyle())
        .accessibilityIdentifier("continue")
    }

    private func beginning(_ beginning: Beginning, _ title: String, _ detail: String, _ name: String) -> some View {
        Button {
            if game.logbook.current == nil { begin(beginning) } else { waiting = beginning }
        } label: {
            row(title, detail: detail, symbol: symbol(beginning))
        }
        .buttonStyle(StillButtonStyle())
        .accessibilityIdentifier("begin-\(name)")
    }

    private func symbol(_ beginning: Beginning) -> String {
        switch beginning {
        case .alone(.curator): "text.book.closed"
        case .alone(.collector): "sailboat"
        case .together: "person.2"
        }
    }

    private func begin(_ beginning: Beginning) {
        waiting = nil
        switch beginning {
        case .alone(let role): game.startAlone(as: role)
        case .together: game.startTogether()
        }
    }

    // MARK: - Pieces

    private func detail(_ shelf: Shelf) -> String {
        switch shelf {
        case .book: "\(game.logbook.inkedAtSea) of \(Logbook.toCollect) colors inked"
        case .journal:
            switch game.logbook.journal.count {
            case 0: "No voyages yet"
            case 1: "1 game"
            default: "\(game.logbook.journal.count) games"
            }
        case .settings: "Partner, colors, sound, and the first lesson"
        }
    }

    private func section(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        HomeSection(title: title, content: content)
    }

    private func row(_ title: String, detail: String, symbol: String) -> some View {
        HomeRow(title: title, detail: detail, symbol: symbol)
    }
}

/// A heading at home, with its rows.
struct HomeSection<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).heading().accessibilityAddTraits(.isHeader)
            content
        }
    }
}

/// One thing to choose at home.
struct HomeRow: View {
    @ScaledMetric(relativeTo: .title2) private var symbolWidth = 32
    let title: String
    let detail: String
    let symbol: String

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: symbol).font(.title2).frame(width: symbolWidth).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.name)
                Text(detail).font(.subheadline).foregroundStyle(Palette.quiet)
            }
            .multilineTextAlignment(.leading)
        }
        .sheet(padding: 14)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}
