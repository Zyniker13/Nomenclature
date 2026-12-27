import Desk
import SwiftUI
import Voyage

/// The Curator's desk: the letter, the unlabeled paint box, and the book with its colors missing.
struct CuratorDesk: View {
    let sailing: Sailing
    let isWide: Bool
    let isBroad: Bool
    /// Dims the paints a letter rules out, for players who asked for it.
    let marksRuledOut: Bool
    let perform: (Deed) -> Void
    @State private var isCrossingOut = false

    private var index: Int { sailing.draft.inView }
    private var landfall: Landfall { sailing.voyage.landfall }
    private var isChoosing: Bool {
        sailing.isPlayersTurn && (sailing.voyage.phase == .asking || sailing.voyage.phase == .printing)
    }

    var body: some View {
        if isBroad {
            HStack(alignment: .top, spacing: 24) {
                VStack(alignment: .leading, spacing: 20) {
                    letter
                    plate
                }
                .frame(width: 300)
                VStack(alignment: .leading, spacing: 20) {
                    paints
                    page
                }
            }
        } else if isWide {
            HStack(alignment: .top, spacing: 24) {
                letter
                plate.frame(width: 240)
            }
            paints
            page
        } else {
            letter
            paints
            page
        }
    }

    // MARK: - The letter

    private var letter: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("\(Phrases.specimen(index)): your partner writes").heading()
            if landfall.letters.indices.contains(index) {
                LetterText(letter: landfall.letters[index], card: sailing.voyage.card).accessibilityIdentifier("letter")
            } else {
                Text("The letters haven’t come yet.").font(.letter).foregroundStyle(Palette.quiet)
            }
            if let inquiry = asked {
                Divider()
                Text(Phrases.question(inquiry)).font(.letter).fixedSize(horizontal: false, vertical: true)
                if landfall.answers.indices.contains(index), let answer = landfall.answers[index] {
                    Text("“\(Phrases.answer(answer)).”")
                        .font(.letter.weight(.bold))
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityLabel("Answer: \(Phrases.answer(answer))")
                        .accessibilityIdentifier("answer")
                }
            }
        }
        .sheet()
        .pointed(at: .letter)
    }

    /// The question about the specimen in view, posted or still being written.
    private var asked: Inquiry? {
        landfall.inquiries.indices.contains(index) ? landfall.inquiries[index] : sailing.draft.inquiries[index]
    }

    /// The plate as it would be printed now.
    private var plate: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Your plate").heading()
            VStack(alignment: .leading, spacing: 8) {
                Swatch(number: sailing.draft.paints[index], height: 72)
                Text(sailing.draft.names[index].map { Book.entry($0).name } ?? "No name yet")
                    .font(.name)
                    .foregroundStyle(sailing.draft.names[index] == nil ? Palette.quiet : Palette.ink)
            }
            .sheet(padding: 10)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: - The paint box

    private var paints: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("The paint box").heading()
                Spacer()
                if isChoosing {
                    Button {
                        isCrossingOut.toggle()
                    } label: {
                        Label("Cross Out", systemImage: "xmark.square")
                    }
                    .buttonStyle(ChipStyle(isOn: isCrossingOut))
                    .accessibilityAddTraits(isCrossingOut ? .isSelected : [])
                    .accessibilityIdentifier("cross-out")
                }
            }
            let possible = marksRuledOut && !landfall.letters.isEmpty ? Set(sailing.voyage.openPaints(for: index)) : nil
            LazyVGrid(columns: [GridItem(.adaptive(minimum: isWide ? 84 : 72), spacing: 8, alignment: .top)], spacing: 8) {
                ForEach(Array(landfall.box.enumerated()), id: \.element) { place, number in
                    paint(number, place: place, isRuledOut: possible.map { !$0.contains(number) } ?? false)
                }
            }
        }
        .accessibilityElement(children: .contain)
        .pointed(at: .paints)
    }

    private func paint(_ number: Int, place: Int, isRuledOut: Bool) -> some View {
        let isChosen = sailing.draft.paints[index] == number
        let isCrossed = sailing.draft.crossedOut[index].contains(number)
        let elsewhere = sailing.draft.paints.firstIndex(of: number).flatMap { $0 == index ? nil : $0 }
        return Button {
            perform(isCrossingOut ? .crossOut(number) : .paint(number))
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Swatch(number: number, height: 48)
                    .overlay { if isCrossed || isRuledOut { cross } }
                    .overlay { if isChosen { Rectangle().strokeBorder(Palette.ink, lineWidth: 4) } }
                    .overlay(alignment: .topTrailing) {
                        if let elsewhere {
                            Text(["A", "B", "C"][elsewhere])
                                .font(.caption.weight(.bold))
                                .foregroundStyle(Color.black)
                                .padding(.horizontal, 5)
                                .background(Palette.mat)
                        }
                    }
                ColorWords(number: number)
            }
            .contentShape(.rect)
        }
        .buttonStyle(StillButtonStyle())
        .disabled(!isChoosing)
        .accessibilityLabel("Paint \(place + 1): \(Book.point(number).spokenDescription)")
        .accessibilityValue(
            [
                isCrossed ? "crossed out" : nil, isRuledOut ? "ruled out by the letter" : nil,
                elsewhere.map { "chosen for \(Phrases.specimen($0))" },
            ].compactMap(\.self).joined(separator: ", ")
        )
        .accessibilityAddTraits(isChosen ? .isSelected : [])
        .accessibilityIdentifier("paint-\(number)")
    }

    /// Two strokes that show on any paint.
    private var cross: some View {
        Image(systemName: "xmark")
            .font(.title2.weight(.bold))
            .foregroundStyle(Color.black)
            .padding(4)
            .background(Palette.mat.opacity(0.85), in: .circle)
    }

    // MARK: - The book

    private var page: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("The book, with its colors missing").heading()
            VStack(alignment: .leading, spacing: 0) {
                if isWide { columnHeads }
                ForEach(landfall.page, id: \.self) { number in
                    if isWide || number != landfall.page.first { Rectangle().fill(Palette.rule).frame(height: 1) }
                    row(number)
                }
            }
            .sheet(padding: isWide ? 16 : 12)
        }
        .accessibilityElement(children: .contain)
        .pointed(at: .page)
    }

    private var columnHeads: some View {
        HStack(spacing: 12) {
            Text("Name").frame(maxWidth: .infinity, alignment: .leading)
            ForEach(Kingdom.allCases, id: \.self) {
                Text(Phrases.kingdom($0)).frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .font(.subheadline)
        .foregroundStyle(Palette.quiet)
        .padding(.bottom, 8)
    }

    @ViewBuilder
    private func row(_ number: Int) -> some View {
        if isWide {
            HStack(alignment: .top, spacing: 12) {
                name(number).frame(maxWidth: .infinity, alignment: .leading)
                ForEach(Kingdom.allCases, id: \.self) { kingdom in
                    example(Inquiry(number: number, kingdom: kingdom)).frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(.vertical, 4)
        } else {
            VStack(alignment: .leading, spacing: 2) {
                name(number)
                ForEach(Kingdom.allCases, id: \.self) { example(Inquiry(number: number, kingdom: $0)) }
            }
            .padding(.vertical, 6)
        }
    }

    private func name(_ number: Int) -> some View {
        let isChosen = sailing.draft.names[index] == number
        let elsewhere = sailing.draft.names.firstIndex(of: number).flatMap { $0 == index ? nil : $0 }
        return Button {
            perform(.name(number))
        } label: {
            HStack(spacing: 6) {
                Image(systemName: isChosen ? "checkmark.square.fill" : "square").foregroundStyle(Palette.quiet)
                Text(Book.entry(number).name).font(.name).multilineTextAlignment(.leading)
                if let elsewhere {
                    Text(["A", "B", "C"][elsewhere]).font(.caption.weight(.bold)).foregroundStyle(Palette.quiet)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(.rect)
        }
        .buttonStyle(StillButtonStyle())
        .disabled(!isChoosing)
        .accessibilityLabel(Book.entry(number).name)
        .accessibilityValue(elsewhere.map { "chosen for \(Phrases.specimen($0))" } ?? "")
        .accessibilityAddTraits(isChosen ? .isSelected : [])
        .accessibilityIdentifier("name-\(number)")
    }

    /// An example can be asked about while there are stamps, and is only something to read after that.
    @ViewBuilder
    private func example(_ inquiry: Inquiry) -> some View {
        if let text = inquiry.example {
            let isAsked = asked == inquiry
            if isChoosing, sailing.voyage.phase == .asking {
                Button {
                    perform(.ask(inquiry))
                } label: {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Image(systemName: isAsked ? "envelope.fill" : "envelope").font(.caption).foregroundStyle(Palette.quiet)
                        Text(text).fontWeight(isAsked ? .bold : .regular).multilineTextAlignment(.leading)
                    }
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .contentShape(.rect)
                }
                .buttonStyle(StillButtonStyle())
                .accessibilityLabel("Ask: \(text)")
                .accessibilityAddTraits(isAsked ? .isSelected : [])
                .accessibilityIdentifier("ask-\(inquiry.number)-\(inquiry.kingdom.rawValue)")
            } else {
                Text(text)
                    .fontWeight(isAsked ? .bold : .regular)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.vertical, isWide ? 11 : 2)
            }
        } else if isWide {
            Color.clear.frame(height: 1).accessibilityHidden(true)
        }
    }
}
