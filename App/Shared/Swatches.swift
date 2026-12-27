import ColorBook
import Desk
import SwiftUI
import Voyage

/// A flat piece of paint on its mat, or an empty place for one.
struct Swatch: View {
    let number: Int?
    var height: CGFloat = 40

    var body: some View {
        if let number {
            Rectangle()
                .fill(Palette.paint(number))
                .frame(height: height)
                .padding(4)
                .background(Palette.mat)
                .overlay { Rectangle().strokeBorder(Palette.rule, lineWidth: 0.5) }
        } else {
            Rectangle()
                .strokeBorder(Palette.quiet, style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                .frame(height: height + 8)
                .overlay {
                    Image(systemName: "questionmark").foregroundStyle(Palette.quiet).accessibilityHidden(true)
                }
        }
    }
}

/// A color in words, for anyone who asked for them.
struct ColorWords: View {
    @Environment(\.describesColors) private var describesColors
    let number: Int

    var body: some View {
        if describesColors {
            Text(Book.point(number).spokenDescription)
                .font(.caption)
                .foregroundStyle(Palette.quiet)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityHidden(true)
        }
    }
}

/// A thing drawn in a color.
struct MotifView: View {
    let motif: Motif
    let number: Int

    var body: some View {
        ZStack {
            Outline(motif.silhouette).fill(Palette.paint(number))
            Outline(motif.detail)
                .stroke(
                    Book.point(number).lightness > 6_000 ? Color.black.opacity(0.35) : Color.white.opacity(0.5),
                    style: StrokeStyle(lineWidth: 1.2, lineCap: .round))
        }
        .aspectRatio(1, contentMode: .fit)
        .padding(10)
        .background(Palette.mat)
        .overlay { Rectangle().strokeBorder(Palette.rule, lineWidth: 0.5) }
        .accessibilityHidden(true)
    }

    private struct Outline: Shape {
        let strokes: [PenStroke]
        init(_ text: String) { strokes = PenStroke.path(text) ?? [] }

        nonisolated func path(in rect: CGRect) -> Path {
            func place(_ point: PenStroke.Point) -> CGPoint {
                CGPoint(x: rect.minX + point.x / 100 * rect.width, y: rect.minY + point.y / 100 * rect.height)
            }
            return Path { path in
                for stroke in strokes {
                    switch stroke {
                    case .move(let end): path.move(to: place(end))
                    case .line(let end): path.addLine(to: place(end))
                    case .curve(let first, let second, let end):
                        path.addCurve(to: place(end), control1: place(first), control2: place(second))
                    case .close: path.closeSubpath()
                    }
                }
            }
        }
    }
}

/// The colors both partners know. In a letter they are the only words.
struct CardView: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let card: [Int]
    /// One row that scrolls sideways, for a narrow screen.
    let isStrip: Bool
    /// Smaller colors, more to a row, for a short screen.
    var isSmall = false
    var chosen: [Int] = []
    var choose: ((Int) -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("The card you share").heading()
            if isStrip {
                ScrollView(.horizontal) {
                    HStack(alignment: .top, spacing: 5) { entries(width: 58) }
                        .padding(3)
                }
                .scrollIndicators(.hidden)
            } else {
                LazyVGrid(
                    columns: [GridItem(.adaptive(minimum: narrowest, maximum: 2 * narrowest), spacing: 8, alignment: .top)],
                    spacing: 8
                ) {
                    entries(width: nil)
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("card")
    }

    private var narrowest: CGFloat { typeSize.isAccessibilitySize ? 165 : isSmall ? 74 : 92 }

    private func entries(width: CGFloat?) -> some View {
        ForEach(card, id: \.self) { number in
            Button {
                choose?(number)
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Swatch(number: number, height: isStrip || isSmall ? 28 : 36)
                    let name = Phrases.short(number, among: card)
                    Text(name)
                        .font(.system(isStrip || isSmall ? .caption2 : .caption, design: .serif).weight(.bold))
                        .lineLimit(isStrip || !name.contains(" ") ? 1 : 2)
                        .minimumScaleFactor(0.7)
                    ColorWords(number: number)
                }
                .padding(isStrip ? 2 : 4)
                .frame(width: width)
                .background(Palette.paper)
                .overlay { if chosen.contains(number) { Rectangle().strokeBorder(Palette.ink, lineWidth: 3) } }
                .contentShape(.rect)
            }
            .buttonStyle(StillButtonStyle())
            .disabled(choose == nil)
            .accessibilityLabel("\(Phrases.short(number, among: card)): \(Book.point(number).spokenDescription)")
            .accessibilityAddTraits(chosen.contains(number) ? .isSelected : [])
            .accessibilityIdentifier("card-\(number)")
        }
    }
}

/// A letter as a sentence, with a dab of each color it names.
struct LetterText: View {
    @Environment(\.colorScheme) private var scheme
    let letter: Letter
    let card: [Int]

    var body: some View {
        Phrases.pieces(letter, card: card)
            .reduce(Text(verbatim: "")) { text, piece in
                switch piece {
                case .words(let words): Text("\(text)\(Text(verbatim: words))")
                case .color(let number, let name):
                    Text("\(text)\(dab(number))\u{202F}\(Text(verbatim: name).fontWeight(.semibold))")
                }
            }
            .font(.letter)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityLabel(Phrases.letter(letter, card: card))
    }

    /// A paint too close to the paper to be seen is drawn as an outline.
    private func dab(_ number: Int) -> Text {
        let lightness = Book.point(number).lightness
        let isHidden = scheme == .dark ? lightness < 3_000 : lightness > 9_400
        return Text(Image(systemName: isHidden ? "square" : "square.fill"))
            .foregroundStyle(isHidden ? Palette.quiet : Palette.paint(number))
    }
}
