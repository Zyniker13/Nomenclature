import ColorBook

/// Everything a partner can do.
public enum Move: Codable, Hashable, Sendable {
    /// One letter for each specimen.
    case send([Letter])
    /// At most one question for each specimen, and each costs a stamp. All nil goes straight to printing.
    case ask([Inquiry?])
    /// An answer wherever there was a question.
    case answer([Likeness?])
    case print([Plate])
    case sailOn
}

public enum MoveProblem: Error, Codable, Hashable, Sendable {
    case notNow
    case wrongCount
    case emptyLetter(specimen: Int)
    case letterTooLong(specimen: Int)
    case repeatedComparison(specimen: Int)
    case notOnTheCard(specimen: Int)
    case notSo(specimen: Int, Comparison)
    case tooClose(specimen: Int, Comparison)
    case notOnThePage(specimen: Int)
    case noSuchExample(specimen: Int)
    case notEnoughStamps
    case notInTheBox(specimen: Int)
    case usedTwice
}

extension Voyage {
    /// Makes a move, or throws the reason it can't be made and changes nothing.
    public mutating func make(_ move: Move) throws(MoveProblem) {
        switch move {
        case .send(let letters):
            guard phase == .writing else { throw .notNow }
            guard letters.count == Charter.specimens else { throw .wrongCount }
            for (index, letter) in letters.enumerated() { try check(letter, specimen: index) }
            landfalls[stop].letters = letters
            phase = .asking
        case .ask(let inquiries):
            guard phase == .asking else { throw .notNow }
            try check(inquiries)
            landfalls[stop].inquiries = inquiries
            landfalls[stop].answers = inquiries.map { _ in nil }
            stamps -= inquiries.compactMap(\.self).count
            phase = inquiries.contains { $0 != nil } ? .answering : .printing
        case .answer(let answers):
            guard phase == .answering else { throw .notNow }
            guard answers.map({ $0 != nil }) == landfall.inquiries.map({ $0 != nil }) else { throw .wrongCount }
            landfalls[stop].answers = answers
            phase = .printing
        case .print(let plates):
            guard phase == .printing else { throw .notNow }
            try check(plates)
            landfalls[stop].plates = plates
            card += landfall.specimens
            phase = .unveiled
        case .sailOn:
            guard phase == .unveiled else { throw .notNow }
            if stop + 1 < landfalls.count {
                stop += 1
                phase = .writing
            } else {
                phase = .home
            }
        }
    }

    /// Checks one letter. Nobody posts a line that isn't clearly so, which is why the Curator can trust every one.
    public func check(_ letter: Letter, specimen index: Int) throws(MoveProblem) {
        guard !letter.comparisons.isEmpty else { throw .emptyLetter(specimen: index) }
        guard letter.comparisons.count <= Letter.limit else { throw .letterTooLong(specimen: index) }
        guard Set(letter.comparisons).count == letter.comparisons.count else {
            throw .repeatedComparison(specimen: index)
        }
        for comparison in letter.comparisons {
            let references = comparison.references
            guard references.allSatisfy(card.contains), Set(references).count == references.count else {
                throw .notOnTheCard(specimen: index)
            }
            switch comparison.verdict(for: Book.point(landfall.specimens[index])) {
            case .so: continue
            case .tooClose: throw .tooClose(specimen: index, comparison)
            case .notSo: throw .notSo(specimen: index, comparison)
            }
        }
    }

    private func check(_ inquiries: [Inquiry?]) throws(MoveProblem) {
        guard inquiries.count == Charter.specimens else { throw .wrongCount }
        for (index, inquiry) in inquiries.enumerated() {
            guard let inquiry else { continue }
            guard landfall.box.contains(inquiry.number) else { throw .notOnThePage(specimen: index) }
            guard inquiry.example != nil else { throw .noSuchExample(specimen: index) }
        }
        guard inquiries.compactMap(\.self).count <= stamps else { throw .notEnoughStamps }
    }

    private func check(_ plates: [Plate]) throws(MoveProblem) {
        guard plates.count == Charter.specimens else { throw .wrongCount }
        for (index, plate) in plates.enumerated() {
            guard landfall.box.contains(plate.paint), landfall.box.contains(plate.name) else {
                throw .notInTheBox(specimen: index)
            }
        }
        guard Set(plates.map(\.paint)).count == plates.count, Set(plates.map(\.name)).count == plates.count else {
            throw .usedTwice
        }
    }

    /// The paints that a specimen's letter leaves open: what a careful Curator could work out by eye.
    public func openPaints(for index: Int) -> [Int] {
        guard landfall.letters.indices.contains(index) else { return landfall.box }
        return landfall.box.filter { landfall.letters[index].allows(Book.point($0)) }
    }
}
