import Foundation

/// The game's few sounds, made here rather than recorded: soft struck notes, as WAV data.
public enum Tones {
    public static let rate = 22_050

    static func notes(for cue: Cue) -> [(pitch: Double, at: Double, loudness: Double)] {
        switch cue {
        case .pen: [(1_320, 0, 0.10)]
        case .refused: [(196, 0, 0.22)]
        case .posted: [(587.33, 0, 0.18), (783.99, 0.08, 0.18)]
        case .unveiled: [(392, 0, 0.18), (493.88, 0.12, 0.18), (587.33, 0.24, 0.20)]
        case .triumph: [(392, 0, 0.18), (493.88, 0.12, 0.18), (587.33, 0.24, 0.20), (783.99, 0.38, 0.24)]
        }
    }

    public static func wave(for cue: Cue) -> Data {
        let notes = notes(for: cue)
        let tail = cue == .pen ? 0.08 : 0.7
        let count = Int(((notes.map(\.at).max() ?? 0) + tail) * Double(rate))
        var samples = Data(capacity: count * 2)
        for index in 0..<count {
            let time = Double(index) / Double(rate)
            var value = 0.0
            for note in notes where time >= note.at {
                let age = time - note.at
                // A quick start and a slow fade, ending in silence so there is no click.
                let shape = min(age / 0.004, 1) * exp(-age * 5 / tail) * min((Double(count) / Double(rate) - time) / 0.01, 1)
                value += note.loudness * shape * (sin(2 * .pi * note.pitch * age) + 0.25 * sin(4 * .pi * note.pitch * age))
            }
            append(UInt16(bitPattern: Int16(max(-1, min(1, value)) * 32_767)), to: &samples)
        }
        var wave = Data("RIFF".utf8)
        append(UInt32(36 + samples.count), to: &wave)
        wave.append(Data("WAVEfmt ".utf8))
        append(UInt32(16), to: &wave)
        append(UInt16(1), to: &wave)
        append(UInt16(1), to: &wave)
        append(UInt32(rate), to: &wave)
        append(UInt32(rate * 2), to: &wave)
        append(UInt16(2), to: &wave)
        append(UInt16(16), to: &wave)
        wave.append(Data("data".utf8))
        append(UInt32(samples.count), to: &wave)
        return wave + samples
    }

    private static func append(_ value: some FixedWidthInteger, to data: inout Data) {
        withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) }
    }
}
