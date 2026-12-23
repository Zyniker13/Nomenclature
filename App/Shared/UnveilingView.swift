import Desk
import SwiftUI
import Voyage

/// The true colors, each beside the plate that was printed for it.
struct UnveilingView: View {
    let sailing: Sailing
    let isWide: Bool

    var body: some View {
        let landfall = sailing.voyage.landfall
        let marks = sailing.voyage.marks(at: sailing.voyage.stop)
        Text("The true colors").font(.heading).accessibilityAddTraits(.isHeader)
        let layout = isWide ? AnyLayout(HStackLayout(alignment: .top, spacing: 16)) : AnyLayout(VStackLayout(spacing: 12))
        layout {
            ForEach(landfall.specimens.indices, id: \.self) { index in
                PrintView(
                    motif: .at(stop: sailing.voyage.stop, index: index), specimen: landfall.specimens[index],
                    plate: landfall.plates[index], mark: marks[index]
                )
                .accessibilityIdentifier("print-\(index)")
            }
        }
        Text("These three colors have joined the card. So far you have \(Phrases.points(sailing.voyage.score)).")
            .foregroundStyle(Palette.quiet)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityIdentifier("score-so-far")
    }
}

/// One printed plate beside its specimen.
struct PrintView: View {
    let motif: Motif
    let specimen: Int
    let plate: Plate
    let mark: PlateMark

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                MotifView(motif: motif, number: specimen).frame(width: 84, height: 84)
                VStack(alignment: .leading, spacing: 4) {
                    Text(Book.entry(specimen).name).font(.name).fixedSize(horizontal: false, vertical: true)
                    ColorWords(number: specimen)
                    Text(Phrases.points(mark.points)).font(.subheadline).foregroundStyle(Palette.quiet)
                }
            }
            Divider()
            Text("Printed").heading()
            HStack(alignment: .top, spacing: 8) {
                Swatch(number: plate.paint, height: 36).frame(width: 84)
                VStack(alignment: .leading, spacing: 4) {
                    Text(Book.entry(plate.name).name)
                        .font(.name)
                        .strikethrough(!mark.nameRight)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(Phrases.mark(mark)).font(.subheadline).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .sheet(padding: 12)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            """
            \(Book.entry(specimen).name), \(Book.point(specimen).spokenDescription). \
            Printed as \(Book.entry(plate.name).name) in \(Book.point(plate.paint).spokenDescription). \
            \(Phrases.mark(mark)) \(Phrases.points(mark.points)).
            """)
    }
}

/// The end of a game, and any finished game opened again from the journal.
struct HomecomingView: View {
    let entry: JournalEntry
    /// Without one, this is a page of the journal.
    var done: (() -> Void)?

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                VStack(spacing: 8) {
                    Text(Phrases.standing(entry.standing)).font(.system(.largeTitle, design: .serif).weight(.bold))
                    Text(Phrases.reception(entry.standing)).font(.letter)
                    Text("\(entry.score) of \(entry.best) points").foregroundStyle(Palette.quiet).monospacedDigit()
                }
                .multilineTextAlignment(.center)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("standing")
                if let done {
                    Button("Done", action: done)
                        .buttonStyle(InkButtonStyle())
                        .keyboardShortcut(.defaultAction)
                        .accessibilityIdentifier("done")
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 260), spacing: 12, alignment: .top)], spacing: 12) {
                    ForEach(Array(entry.prints.enumerated()), id: \.offset) { index, print in
                        PrintView(
                            motif: .at(stop: index / Charter.specimens, index: index % Charter.specimens),
                            specimen: print.specimen, plate: print.plate, mark: print.mark)
                    }
                }
            }
            .padding(20)
            .frame(maxWidth: 960)
            .frame(maxWidth: .infinity)
        }
        .background(Palette.ground)
    }
}
