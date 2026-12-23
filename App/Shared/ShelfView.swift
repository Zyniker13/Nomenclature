import ColorBook
import Desk
import Partners
import SwiftUI
import Voyage

/// A page taken from the shelf: the book, the journal, or the settings.
struct ShelfView: View {
    let shelf: HomeView.Shelf
    let game: Game
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                switch shelf {
                case .book: BookView(logbook: game.logbook)
                case .journal: JournalView(journal: game.logbook.journal)
                case .settings: SettingsView(game: game) { dismiss() }
                }
            }
            .background(Palette.ground)
            .navigationTitle(shelf.title)
            #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Close") { dismiss() }.accessibilityIdentifier("close")
                }
            }
        }
        .environment(\.describesColors, game.preferences.describesColors)
        .foregroundStyle(Palette.ink)
        .tint(Palette.ink)
        #if os(macOS)
            .frame(width: 640, height: 560)
        #endif
    }
}

/// The whole book. A color is blank until the player has seen it settled.
struct BookView: View {
    let logbook: Logbook

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
                Text(
                    """
                    Werner’s Nomenclature of Colours, arranged by Patrick Syme, 1821. A color is inked once you have settled it on a \
                    voyage. Eleven colors stay ashore: they are inked from the start, and never set as specimens.
                    """
                )
                .font(.subheadline)
                .foregroundStyle(Palette.quiet)
                .fixedSize(horizontal: false, vertical: true)
                ForEach(Book.werner.entries) { entry in
                    if let number = entry.number { row(entry, number) }
                }
            }
            .padding(20)
        }
    }

    private func row(_ entry: NamedColor, _ number: Int) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Swatch(number: logbook.isInked(number) ? number : nil, height: 56).frame(width: 84)
            VStack(alignment: .leading, spacing: 3) {
                Text("\(number). \(entry.name)").font(.name)
                if logbook.isInked(number) { ColorWords(number: number) }
                ForEach(Kingdom.allCases, id: \.self) { kingdom in
                    if let example = entry.example(kingdom) {
                        Text("\(Text(Phrases.kingdom(kingdom)).foregroundStyle(Palette.quiet))  \(example)").font(.subheadline)
                    }
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .sheet(padding: 10)
        .accessibilityElement(children: .combine)
        .accessibilityValue(logbook.isInked(number) ? entry.point.spokenDescription : "not inked yet")
    }
}

/// Every finished game, newest first.
struct JournalView: View {
    let journal: [JournalEntry]

    var body: some View {
        if journal.isEmpty {
            ContentUnavailableView(
                "No Voyages Yet", systemImage: "sailboat", description: Text("Finished voyages are bound here with their plates.")
            )
        } else {
            List(journal) { entry in
                NavigationLink {
                    HomecomingView(entry: entry).navigationTitle(entry.day.text)
                } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(Phrases.standing(entry.standing)).font(.name)
                            Spacer()
                            Text("\(entry.score) of \(entry.best)").monospacedDigit().foregroundStyle(Palette.quiet)
                        }
                        HStack(spacing: 0) {
                            ForEach(Array(entry.prints.enumerated()), id: \.offset) { _, print in
                                Rectangle().fill(Palette.paint(print.plate.paint))
                            }
                        }
                        .frame(height: 18)
                        .accessibilityHidden(true)
                        Text("\(entry.day.text), \(Phrases.kept(entry))").font(.subheadline).foregroundStyle(Palette.quiet)
                    }
                    .padding(.vertical, 4)
                }
            }
            .scrollContentBackground(.hidden)
        }
    }
}

struct SettingsView: View {
    let game: Game
    let close: () -> Void

    var body: some View {
        @Bindable var game = game
        Form {
            Section {
                Picker("Your partner", selection: $game.preferences.skill) {
                    ForEach(Skill.allCases, id: \.self) { Text(Phrases.skill($0)).tag($0) }
                }
            } header: {
                Text("Partner")
            } footer: {
                Text("A seasoned partner knows the book by heart. This applies to the next voyage you sail alone.")
            }
            Section {
                Toggle("Mark paints the letter rules out", isOn: $game.preferences.marksRuledOutPaints)
                Toggle("Describe colors in words", isOn: $game.preferences.describesColors)
                    .accessibilityIdentifier("describe-colors")
            } header: {
                Text("Help with colors")
            } footer: {
                Text("With both on, you can play without telling colors apart.")
            }
            Section("Sound and touch") {
                Toggle("Sounds", isOn: $game.preferences.sound)
                #if os(iOS)
                    Toggle("Haptics", isOn: $game.preferences.haptics)
                #endif
            }
            Section("Help") {
                Button("Play the First Lesson Again") {
                    close()
                    game.startGuide()
                }
                .accessibilityIdentifier("replay-guide")
                NavigationLink("About the Book and Its Colors") { CreditsView() }
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
    }
}

struct CreditsView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("The names and examples come from Werner’s Nomenclature of Colours, second edition, 1821, by Patrick Syme.")
                Text(
                    """
                    Its colors were painted by hand, and no two copies match. The ones here were measured from two scanned \
                    copies: one at the Getty Research Institute, by way of the Internet Archive, and one at the Smithsonian \
                    Libraries. Two hundred years have changed some paints, and a screen can’t show every one exactly.
                    """)
                Text("The book is in the public domain. Its spelling has been made modern.")
            }
            .font(.body)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: 560, alignment: .leading)
            .padding(24)
            .frame(maxWidth: .infinity)
        }
        .background(Palette.ground)
        .navigationTitle("About the Book")
    }
}
