/// The seven plain hue words, in order round the color wheel.
public enum HueWord: String, Codable, CaseIterable, Sendable {
    case red, orange, yellow, green, blue, violet, purple

    /// The word for an angle in hundredths of a degree. The borders follow the color words that Ridgway's
    /// names use.
    public init(hue: Int) {
        let turn = hue % ColorPoint.fullTurn
        switch turn < 0 ? turn + ColorPoint.fullTurn : turn {
        case ..<3_900: self = .red
        case ..<7_200: self = .orange
        case ..<10_700: self = .yellow
        case ..<20_500: self = .green
        case ..<27_800: self = .blue
        case ..<31_500: self = .violet
        case ..<35_700: self = .purple
        default: self = .red
        }
    }
}

extension ColorPoint {
    public var hueWord: HueWord { HueWord(hue: hue) }

    /// How light the color is, in a word or two.
    public var lightnessWords: String {
        switch lightness {
        case ..<3_300: "very dark"
        case ..<5_000: "dark"
        case ..<6_800: "medium"
        case ..<8_400: "light"
        default: "very light"
        }
    }

    /// How bold the color is, in a word. A near-gray is "grayish".
    public var boldnessWord: String {
        switch chroma {
        case ..<Self.nearGrayChroma: "grayish"
        case ..<600: "dull"
        case ..<1_100: "soft"
        case ..<1_600: "strong"
        default: "vivid"
        }
    }

    /// The everyday word for the color: a hue word, or brown, olive, pink, gray, black, or white.
    public var everydayWord: String {
        if isNearGray { return lightness < 3_000 ? "black" : lightness > 9_300 ? "white" : "gray" }
        switch hueWord {
        case .red where lightness > 7_200: return "pink"
        case .orange where lightness < 6_400: return "brown"
        case .yellow where lightness < 6_800: return "olive"
        case let word: return word.rawValue
        }
    }

    /// A spoken description, such as "dark, soft blue", for VoiceOver and the read-out assist.
    public var spokenDescription: String {
        let word = everydayWord
        if word == "black" || word == "white" { return word }
        return word == "gray" ? "\(lightnessWords) gray" : "\(lightnessWords), \(boldnessWord) \(word)"
    }
}
