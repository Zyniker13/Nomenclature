import Partners
import Voyage

/// The part of the screen a step points to.
public enum GuideFocus: String, Codable, Sendable {
    case none, specimens, letter, paints, page, card, relations, commit
}

/// One step: either something to read, or something to do.
public struct GuideStep: Hashable, Sendable {
    public enum Task: Hashable, Sendable {
        case read
        /// Exactly this deed.
        case exactly(Deed)
        /// Anything the rules allow, until this deed is done.
        case freely(until: Deed)
    }
    public let text: String
    public let focus: GuideFocus
    public let task: Task
    /// What the step wants, said when the player does something else.
    public let wish: String

    init(_ text: String, focus: GuideFocus = .none, _ task: Task = .read, wish: String = "Read this first, then choose Continue.")
    {
        self.text = text
        self.focus = focus
        self.task = task
        self.wish = wish
    }
}

/// The first game. It is a real voyage of two stops through the real rules, on set colors, and it can't be lost.
public struct Guide: Codable, Hashable, Sendable {
    public private(set) var position = 0

    public init() {}

    public var isFinished: Bool { position >= Self.steps.count }
    public var step: GuideStep { Self.steps[min(position, Self.steps.count - 1)] }

    public func permits(_ deed: Deed) -> Bool {
        guard !isFinished else { return true }
        switch step.task {
        case .read: return false
        case .exactly(let wanted): return deed == wanted
        case .freely: return true
        }
    }

    mutating func did(_ deed: Deed) {
        guard !isFinished else { return }
        switch step.task {
        case .exactly(deed), .freely(until: deed): position += 1
        default: break
        }
    }

    mutating func advance() {
        if !isFinished, step.task == .read { position += 1 }
    }

    // MARK: - The set voyage

    public static func voyage() -> Voyage {
        Voyage(lesson: [
            // Prussian Blue, Orpiment Orange, and Siskin Green, with Duck Green as the other dark paint.
            (specimens: [25, 78, 61], others: [55, 90]),
            // Aurora Red, Verdigris Green, and Honey Yellow.
            (specimens: [86, 50, 70], others: [38, 105]),
        ])
    }

    static func partnerMove(in voyage: Voyage) -> Move? {
        switch (voyage.stop, voyage.phase) {
        case (0, .writing):
            .send([
                Letter([.darker(than: 103)]),
                Letter([.nearer(to: 84, than: 31), .lighter(than: 84), .bolder(than: 103)]),
                Letter([.nearer(to: 66, than: 1), .lighter(than: 54), .duller(than: 66)]),
            ])
        case (0, .answering):
            .answer(
                zip(voyage.landfall.specimens, voyage.landfall.inquiries).map { specimen, inquiry in
                    inquiry.map { Likeness.honest(for: specimen, about: $0) }
                })
        case (1, .asking): .ask([Inquiry(number: 86, kingdom: .vegetable), nil, nil])
        case (1, .printing): Partner.move(in: voyage, as: .curator, skill: .seasoned)
        default: nil
        }
    }

    // MARK: - The script

    public static let steps: [GuideStep] = [
        GuideStep(
            """
            Two partners are naming colors. The Collector is abroad and can see each color. The Curator is at home with \
            the book of names. You are the Curator.
            """),
        GuideStep("Your partner has sent letters about three specimens. This one is Specimen A.", focus: .letter),
        GuideStep(
            """
            A letter only compares the specimen with colors on the card, which you both know. This one says it is darker \
            than the Chestnut.
            """, focus: .card),
        GuideStep(
            "Here is your paint box. Two paints are darker than the Chestnut: a green and a blue. The letter can't tell you which.",
            focus: .paints),
        GuideStep(
            """
            So ask. The book gives examples for each name. In the row for Duck Green, choose “Neck of the mallard.”
            """, focus: .page, .exactly(.ask(Inquiry(number: 55, kingdom: .animal))),
            wish: "In the row for Duck Green, choose “Neck of the mallard.”"),
        GuideStep(
            "Each question costs a stamp, and stamps left at the end are worth a point each. Post your question.",
            focus: .commit, .exactly(.commit), wish: "Post your question."),
        GuideStep(
            "Far off, says your partner. A mallard’s neck is dark green, so the specimen must be the dark blue.", focus: .letter),
        GuideStep(
            "Choose the dark blue paint.", focus: .paints, .exactly(.paint(25)), wish: "Choose the dark blue paint."),
        GuideStep(
            "Now its name. The paints have no labels, so you must match them yourself. Choose Prussian Blue.", focus: .page,
            .exactly(.name(25)), wish: "Choose the name Prussian Blue."),
        GuideStep(
            """
            Specimens B and C are yours to work out. Read each letter, and choose a paint and a name. Then print the plates.
            """, focus: .specimens, .freely(until: .commit)),
        GuideStep(
            """
            Here are the true colors. A plate earns a point for the paint, a point for the name, and one more for both. Right \
            or wrong, all three colors join the card, and you can both use them from now on.
            """, focus: .none),
        GuideStep(
            "Sail on. This time you are the Collector.", focus: .commit, .exactly(.sailOn), wish: "Choose Sail On."),
        GuideStep("Now you see the colors, and your partner has the book. Describe Specimen A.", focus: .specimens),
        GuideStep(
            "It is a red. Choose “Nearer” to begin a line.", focus: .relations, .exactly(.relation(.nearer)),
            wish: "Choose “Nearer.”"),
        GuideStep("Now choose Scarlet on the card.", focus: .card, .exactly(.reference(84)), wish: "Choose Scarlet on the card."),
        GuideStep(
            "Nearer the Scarlet than what? Choose Snow.", focus: .card, .exactly(.reference(1)),
            wish: "Choose Snow on the card."),
        GuideStep(
            """
            Your letter must be true. If a line is wrong, or too close to call, it won’t be written. Give each specimen up to \
            three lines, and send the letters.
            """, focus: .specimens, .freely(until: .commit)),
        GuideStep(
            """
            Your partner asks if Specimen A is like the red on an apple. Compare it in your mind, and answer by eye. Then \
            send your answer.
            """, focus: .letter, .freely(until: .commit)),
        GuideStep(
            "Your partner has printed the plates. A full voyage has five stops, and the box grows as your card does.",
            focus: .none),
    ]
}
