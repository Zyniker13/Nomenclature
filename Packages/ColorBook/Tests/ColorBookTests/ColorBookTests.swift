import Foundation
import Testing

@testable import ColorBook

@Suite struct ColorPointTests {
    @Test func differencesAreSigned() {
        let light = ColorPoint(lightness: 8_000, a: 0, b: 300, chroma: 300, hue: 9_000)
        let dark = ColorPoint(lightness: 3_000, a: 400, b: 0, chroma: 400, hue: 0)
        #expect(light.lightnessDifference(from: dark) == 5_000)
        #expect(dark.lightnessDifference(from: light) == -5_000)
        #expect(light.chromaDifference(from: dark) == -100)
        #expect(light.distance(to: dark) == 5_024)
        #expect(light.distance(to: light) == 0)
        #expect(light.nearness(to: light, over: dark) == 5_024)
    }

    @Test(arguments: [
        (1_000, 35_000, 2_000), (35_000, 1_000, -2_000), (18_000, 0, 18_000), (0, 18_000, 18_000), (5, 5, 0),
    ])
    func hueTakesTheShortestWay(hue: Int, other: Int, expected: Int) {
        let first = ColorPoint(lightness: 0, a: 0, b: 0, chroma: 1_000, hue: hue)
        let second = ColorPoint(lightness: 0, a: 0, b: 0, chroma: 1_000, hue: other)
        #expect(first.hueDifference(from: second) == expected)
    }

    @Test func squareRootIsExact() {
        for value in [0, 1, 2, 3, 4, 99, 100, 101, 999_999, 1_000_000, 1_000_001, 499_999_999] {
            let root = ColorPoint.integerSquareRoot(value)
            #expect(root * root <= value && (root + 1) * (root + 1) > value)
        }
    }

    @Test func wordsReadNaturally() {
        func words(_ hex: String) -> String? { SRGB(hex: hex)?.point.spokenDescription }
        #expect(words("#ffffff") == "white")
        #expect(words("#000000") == "black")
        #expect(words("#808080") == "medium gray")
        #expect(words("#335185") == "dark, soft blue")
        #expect(words("#5b3a29") == "dark, dull brown")
        #expect(words("#f4b6c2") == "light, soft pink" || words("#f4b6c2") == "very light, soft pink")
        #expect(words("#ff0000")?.hasSuffix("vivid red") == true)
        #expect(HueWord(hue: -100) == .red)
        #expect(HueWord(hue: 36_000) == .red)
    }
}

@Suite struct SRGBTests {
    @Test func hexRoundTrips() {
        #expect(SRGB(hex: "#0a0B0c")?.hex == "#0a0b0c")
        #expect(SRGB(hex: "335185") == SRGB(red: 0x33, green: 0x51, blue: 0x85))
        for bad in ["", "#12345", "#1234567", "#12345g", "+12345", "é2345"] { #expect(SRGB(hex: bad) == nil) }
    }

    @Test func okLabRoundTrips() {
        for red in stride(from: 0, through: 255, by: 51) {
            for green in stride(from: 0, through: 255, by: 51) {
                for blue in stride(from: 0, through: 255, by: 51) {
                    let color = SRGB(red: UInt8(red), green: UInt8(green), blue: UInt8(blue))
                    #expect(color.oklab.srgb == color)
                    #expect(color.oklab.isInSRGB)
                }
            }
        }
        #expect(!OKLab(lightness: 0.6, a: 0.4, b: 0.1).isInSRGB)
    }

    @Test func knownPoints() {
        let red = SRGB(red: 255, green: 0, blue: 0).point
        #expect(red == ColorPoint(lightness: 6_280, a: 2_249, b: 1_258, chroma: 2_577, hue: 2_922))
        let contrast = SRGB(red: 0, green: 0, blue: 0).contrast(with: SRGB(red: 255, green: 255, blue: 255))
        #expect(abs(contrast - 21) < 0.001)
    }
}

@Suite struct NameBookTests {
    let book = NameBook.ridgway1912

    @Test func ridgwayIsWhole() {
        #expect(book.problems().isEmpty)
        #expect(book.entries.count == 1_117)
        #expect(book.picturable.count == 455)
        #expect(Set(book.picturable.compactMap(\.kind)) == Set(NameKind.allCases))
        let prussian = book.entry(id: "prussian-blue")
        #expect(prussian?.root == "Prussian")
        #expect(prussian?.colorWord == "Blue")
        #expect(prussian?.kind == .place)
        #expect(prussian?.srgb.hex == "#335185")
        #expect(book.entry(id: "dragons-blood-red")?.root == "Dragon's-blood")
    }

    /// Daily puzzles and shared codes are rebuilt from a seed, so this must not change within version 1.
    @Test func thePicturableListIsFixed() {
        var digest: UInt64 = 0
        for entry in book.picturable {
            for byte in entry.id.utf8 { digest = SplitMix64.derive(from: digest ^ UInt64(byte)) }
            for value in [entry.point.lightness, entry.point.a, entry.point.b, entry.point.chroma, entry.point.hue] {
                digest = SplitMix64.derive(from: digest ^ UInt64(bitPattern: Int64(value)))
            }
        }
        #expect(digest == 0xE320_3CF7_462D_F73D)
    }

    @Test func namesShowTheirMarkOnlyWhenAsked() throws {
        let entry = try #require(book.entry(id: "prussian-blue"))
        #expect(book.displayName(of: entry) == "Prussian Blue")
        let marked = NameBook(
            id: "marked", title: "Marked", source: "Test",
            terms: BookTerms(status: .licensed, notice: "Test", namePrefix: "ACME®"),
            entries: [entry])
        #expect(marked.displayName(of: entry) == "ACME® Prussian Blue")
        #expect(marked.displayRoot(of: entry) == "ACME® Prussian")
    }

    @Test func booksRoundTripThroughJSON() throws {
        let entry = NamedColor(
            id: "scotch-blue", name: "Scotch Blue", root: "Scotch", colorWord: "Blue", family: .blue, kind: .place,
            srgb: SRGB(red: 40, green: 50, blue: 90), number: 24,
            examples: NameExamples(
                animal: "Throat of Blue Titmouse", vegetable: "Stamina of Single Purple Anemone",
                mineral: "Blue Copper Ore"),
            note: "Test")
        let small = NameBook(
            id: "small", title: "Small", source: "Test", terms: BookTerms(status: .open, notice: "Test"),
            entries: [entry])
        #expect(try NameBook(json: JSONEncoder().encode(small)) == small)
    }

    @Test func aBadBookIsRefused() throws {
        let color = SRGB(red: 40, green: 50, blue: 90)
        let wrong = SRGB(red: 200, green: 50, blue: 90).point
        let entries = [
            NamedColor(id: "x", name: "Scotch Blue", root: "Scotch", srgb: color),
            NamedColor(id: "x", name: "Blue", root: "Scotch", srgb: color, point: wrong),
        ]
        let bad = NameBook(
            id: "bad", title: "Bad", source: "Test", terms: BookTerms(status: .open, notice: "Test"), entries: entries)
        #expect(bad.problems().count == 3)
        #expect(throws: NameBookError.self) { try NameBook(json: JSONEncoder().encode(bad)) }
        #expect(throws: (any Error).self) { try NameBook(json: Data("{}".utf8)) }
    }
}

@Suite struct SeededRNGTests {
    @Test func theSequenceNeverChanges() {
        // The first outputs of xoshiro256** seeded with 0 through SplitMix64.
        var zero = SeededRNG(seed: 0)
        #expect(
            (0..<3).map { _ in zero.nextUInt64() } == [
                0x99EC_5F36_CB75_F2B4, 0xBF6E_1F78_4956_452A, 0x1A5F_849D_4933_E6E0,
            ])
        var rng = SeededRNG(seed: 1912)
        #expect(Set(rng.shuffled(Array(0..<50))) == Set(0..<50))
        #expect((0..<1_000).allSatisfy { _ in (0..<7).contains(rng.below(7)) })
    }

    @Test func savedStateCarriesOn() throws {
        var rng = SeededRNG(seed: 7)
        _ = rng.nextUInt64()
        var restored = try JSONDecoder().decode(SeededRNG.self, from: JSONEncoder().encode(rng))
        #expect(restored.nextUInt64() == rng.nextUInt64())
    }
}
