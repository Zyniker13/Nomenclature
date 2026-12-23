import ColorBook
import Foundation

/// The 1821 book. A color is known everywhere by the number the book gives it, from 1 to 110.
public enum Book {
    public static let werner: NameBook = {
        guard let url = Bundle.module.url(forResource: "werner-1821", withExtension: "json"),
            let data = try? Data(contentsOf: url), let book = try? NameBook(json: data),
            book.entries.map(\.number) == (1...110).map(Optional.some)
        else { preconditionFailure("The game was built without a sound werner-1821.json") }
        return book
    }()

    public static let numbers = 1...110

    public static func entry(_ number: Int) -> NamedColor { werner.entries[number - 1] }
    public static func point(_ number: Int) -> ColorPoint { entry(number).point }

    /// Colors that never go on a voyage. They are still in the book for anyone to read.
    ///
    /// - Whites 2 to 6 and 8 look alike on a screen.
    /// - 35, 49, 60, and 89 have aged so far from their names that the name would be an unfair clue.
    /// - 88 is named for human skin and describes only one.
    public static let ashore: Set<Int> = [2, 3, 4, 5, 6, 8, 35, 49, 60, 88, 89]

    public static let seaworthy: [Int] = numbers.filter { !ashore.contains($0) }
}

/// The book's three columns of examples.
public enum Kingdom: String, Codable, CaseIterable, Sendable {
    case animal, vegetable, mineral
}

extension NamedColor {
    public func example(_ kingdom: Kingdom) -> String? {
        switch kingdom {
        case .animal: examples?.animal
        case .vegetable: examples?.vegetable
        case .mineral: examples?.mineral
        }
    }
}
