import Desk
import SwiftUI
import Voyage

/// The Collector's desk: the true color, and the letter or answer about it.
struct CollectorDesk: View {
    let sailing: Sailing
    let isWide: Bool
    let perform: (Deed) -> Void

    private var index: Int { sailing.draft.inView }
    private var specimen: Int { sailing.voyage.landfall.specimens[index] }

    var body: some View {
        if isWide {
            HStack(alignment: .top, spacing: 24) {
                picture.frame(maxWidth: 420)
                work
            }
        } else {
            picture
            work
        }
    }

    private var picture: some View {
        HStack(spacing: 8) {
            MotifView(motif: .at(stop: sailing.voyage.stop, index: index), number: specimen)
            VStack(alignment: .leading, spacing: 4) {
                Rectangle().fill(Palette.paint(specimen))
                ColorWords(number: specimen)
            }
        }
        .frame(height: isWide ? 200 : 132)
        .sheet(padding: 12)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(Phrases.specimen(index)): \(Book.point(specimen).spokenDescription)")
        .accessibilityIdentifier("true-color")
    }

    @ViewBuilder
    private var work: some View {
        VStack(alignment: .leading, spacing: 16) {
            letter.pointed(at: .letter)
            if sailing.voyage.phase == .writing, sailing.isPlayersTurn { relations.pointed(at: .relations) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var letter: some View {
        let landfall = sailing.voyage.landfall
        VStack(alignment: .leading, spacing: 12) {
            if sailing.voyage.phase == .writing {
                Text("Your letter").heading()
                draft
            } else {
                Text("You wrote").heading()
                LetterText(letter: landfall.letters[index], card: sailing.voyage.card)
                if let inquiry = landfall.inquiries.indices.contains(index) ? landfall.inquiries[index] : nil {
                    Divider()
                    question(inquiry)
                } else if sailing.voyage.phase == .answering {
                    Text("There is no question about this one.").foregroundStyle(Palette.quiet)
                }
            }
        }
        .sheet()
    }

    @ViewBuilder
    private var draft: some View {
        let lines = sailing.draft.lines[index]
        if lines.isEmpty, sailing.draft.relation == nil {
            Text("It is…").font(.letter).foregroundStyle(Palette.quiet)
        }
        ForEach(Array(lines.enumerated()), id: \.element) { place, line in
            HStack {
                LetterText(letter: Letter([line]), card: sailing.voyage.card)
                Spacer(minLength: 8)
                Button {
                    perform(.removeLine(place))
                } label: {
                    Image(systemName: "xmark").frame(width: 44, height: 44).contentShape(.rect)
                }
                .buttonStyle(StillButtonStyle())
                .accessibilityLabel("Take out: \(Phrases.line(line, card: sailing.voyage.card))")
                .accessibilityIdentifier("remove-\(place)")
            }
        }
        if let relation = sailing.draft.relation {
            Text(unfinished(relation)).font(.letter).foregroundStyle(Palette.quiet).accessibilityIdentifier("unfinished-line")
        }
    }

    private func unfinished(_ relation: Relation) -> String {
        let start = "It is \(Phrases.relation(relation).lowercased())"
        guard relation == .nearer else { return "\(start) the…" }
        guard let near = sailing.draft.references.first else { return "\(start) the…" }
        return "\(start) the \(Phrases.short(near, among: sailing.voyage.card)) than the…"
    }

    private var relations: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(sailing.draft.relation == nil ? "Begin a line" : "Now choose a color on the card").heading()
            Flow {
                ForEach(Relation.allCases, id: \.self) { relation in
                    Button(Phrases.relation(relation)) { perform(.relation(relation)) }
                        .buttonStyle(ChipStyle(isOn: sailing.draft.relation == relation))
                        .accessibilityAddTraits(sailing.draft.relation == relation ? .isSelected : [])
                        .accessibilityIdentifier("relation-\(relation.rawValue)")
                }
            }
        }
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder
    private func question(_ inquiry: Inquiry) -> some View {
        Text(Phrases.question(inquiry)).font(.letter).fixedSize(horizontal: false, vertical: true)
        if sailing.voyage.phase == .answering {
            Flow {
                ForEach(Likeness.allCases, id: \.self) { likeness in
                    let isOn = sailing.draft.answers[index] == likeness
                    Button(Phrases.answer(likeness)) { perform(.answer(likeness)) }
                        .buttonStyle(ChipStyle(isOn: isOn))
                        .accessibilityAddTraits(isOn ? .isSelected : [])
                        .accessibilityIdentifier("answer-\(likeness.rawValue)")
                }
            }
            if let honest = sailing.honestAnswer(for: index) {
                Button {
                    perform(.answer(honest))
                } label: {
                    Label("I don’t know what that looks like", systemImage: "building.columns").frame(minHeight: 44)
                }
                .buttonStyle(StillButtonStyle())
                .font(.subheadline)
                .foregroundStyle(Palette.quiet)
                .accessibilityHint("The museum answers for you.")
                .accessibilityIdentifier("answer-museum")
            }
        } else if let answer = sailing.voyage.landfall.answers.indices.contains(index)
            ? sailing.voyage.landfall.answers[index] : nil
        {
            Text("You answered: \(Phrases.answer(answer)).")
        }
    }
}
