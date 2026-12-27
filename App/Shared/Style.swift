import ColorBook
import Desk
import SwiftUI
import Voyage

/// Every color but the specimens' is a plain gray, so that nothing on the screen tints the eye.
enum Palette {
    static let ground = gray(light: 0.882, dark: 0.13)
    static let paper = gray(light: 1, dark: 0.20)
    static let ink = gray(light: 0.12, dark: 0.93)
    static let quiet = gray(light: 0.32, dark: 0.72)
    static let rule = gray(light: 0.80, dark: 0.36)
    /// The mat round a paint is the same light gray in both appearances, so a paint looks the same in both.
    static let mat = Color(white: 0.97)

    private static func gray(light: Double, dark: Double) -> Color {
        #if os(macOS)
            Color(
                nsColor: NSColor(name: nil) { appearance in
                    NSColor(white: appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light, alpha: 1)
                })
        #else
            Color(uiColor: UIColor { UIColor(white: $0.userInterfaceStyle == .dark ? dark : light, alpha: 1) })
        #endif
    }

    static func paint(_ number: Int) -> Color {
        let color = Book.entry(number).srgb
        return Color(
            .sRGB, red: Double(color.red) / 255, green: Double(color.green) / 255, blue: Double(color.blue) / 255)
    }
}

extension Font {
    /// The names, as the book sets them.
    static let name = Font.system(.headline, design: .serif).weight(.bold)
    static let letter = Font.system(.title3, design: .serif).italic()
    static let heading = Font.system(.title2, design: .serif).weight(.bold)
}

extension EnvironmentValues {
    /// Whether each color is also written in words.
    @Entry var describesColors = false
    /// The part of the desk the guide is pointing to.
    @Entry var guideFocus = GuideFocus.none
}

/// A white sheet lying on the ground.
struct Sheet: ViewModifier {
    var padding: CGFloat = 16
    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Palette.paper, in: .rect(cornerRadius: 3))
    }
}

/// Outlines a part of the desk while the guide speaks of it, and gives it a place to scroll to.
struct Pointed: ViewModifier {
    @Environment(\.guideFocus) private var focus
    let part: GuideFocus

    func body(content: Content) -> some View {
        content
            .overlay {
                if focus == part {
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(Palette.ink, lineWidth: 3)
                        .padding(-6)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .id(part)
    }
}

extension View {
    func sheet(padding: CGFloat = 16) -> some View { modifier(Sheet(padding: padding)) }
    func pointed(at part: GuideFocus) -> some View { modifier(Pointed(part: part)) }
    func heading() -> some View { font(.subheadline.weight(.semibold)).foregroundStyle(Palette.quiet) }
}

/// The one button that hands work over, and the plainer ones round it. A button that can't be used yet turns gray instead
/// of fading, so that its words can still be read.
struct InkButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    var isPlain = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .frame(minHeight: 44)
            .foregroundStyle(isEnabled ? (isPlain ? Palette.ink : Palette.paper) : Palette.quiet)
            .background(isPlain ? Palette.paper : isEnabled ? Palette.ink : Palette.rule, in: .rect(cornerRadius: 6))
            .overlay { if isPlain { RoundedRectangle(cornerRadius: 6).strokeBorder(Palette.rule) } }
            .opacity(configuration.isPressed ? 0.7 : 1)
            .contentShape(.rect)
    }
}

/// A button that is also something to look at. Unlike the plain style it never fades when it can't be used, because a
/// faded paint is a different color.
struct StillButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.scaleEffect(configuration.isPressed ? 0.97 : 1)
    }
}

/// A choice that can be on or off.
struct ChipStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    var isOn = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(isOn ? .semibold : .regular))
            .multilineTextAlignment(.leading)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .frame(minHeight: 44)
            .foregroundStyle(isEnabled ? (isOn ? Palette.paper : Palette.ink) : Palette.quiet)
            .background(isEnabled ? (isOn ? Palette.ink : Palette.paper) : Palette.ground, in: .rect(cornerRadius: 6))
            .overlay { RoundedRectangle(cornerRadius: 6).strokeBorder(isOn ? Palette.ink : Palette.rule) }
            .opacity(configuration.isPressed ? 0.7 : 1)
            .contentShape(.rect)
    }
}

/// Lays its children in rows, wrapping where the width runs out.
struct Flow: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(subviews, width: proposal.width ?? .infinity).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (subview, frame) in zip(subviews, arrange(subviews, width: bounds.width).frames) {
            subview.place(
                at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY), proposal: ProposedViewSize(frame.size))
        }
    }

    private func arrange(_ subviews: Subviews, width: CGFloat) -> (frames: [CGRect], size: CGSize) {
        var frames: [CGRect] = []
        var origin = CGPoint.zero
        var rowHeight: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(ProposedViewSize(width: width.isFinite ? width : nil, height: nil))
            if origin.x > 0, origin.x + size.width > width {
                origin = CGPoint(x: 0, y: origin.y + rowHeight + spacing)
                rowHeight = 0
            }
            frames.append(CGRect(origin: origin, size: size))
            origin.x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        return (frames, CGSize(width: frames.map(\.maxX).max() ?? 0, height: origin.y + rowHeight))
    }
}
