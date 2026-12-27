import Desk
import SwiftUI
import Voyage

/// The table during a landfall: the work of whichever seat this is, over the shared card.
struct DeskView: View {
    let game: Game
    let sailing: Sailing
    /// What is wrong with a far voyage, if something is.
    let trouble: String?
    @State private var size = CGSize(width: 400, height: 800)
    @Environment(\.dynamicTypeSize) private var typeSize

    private var isWide: Bool { size.width >= 760 && !typeSize.isAccessibilitySize }
    /// Room for the book beside the letter, and not only below it.
    private var isBroad: Bool { isWide && size.width >= 960 }
    /// The card and the button stay in sight, unless that would leave no room for anything else.
    private var isPinned: Bool { size.height >= 560 && !typeSize.isAccessibilitySize }
    /// Too short for the card at its full size, as a tablet is on its side.
    private var isShort: Bool { isWide && size.height < 900 }
    private var isUnveiled: Bool { sailing.voyage.phase == .unveiled }

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollViewReader { scroll in
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        if typeSize.isAccessibilitySize { whereabouts }
                        if isUnveiled {
                            UnveilingView(sailing: sailing, isWide: isWide)
                        } else {
                            SpecimenTabs(sailing: sailing) { game.perform($0) }
                            if sailing.seat == .collector {
                                CollectorDesk(sailing: sailing, isWide: isWide) { game.perform($0) }
                            } else {
                                CuratorDesk(
                                    sailing: sailing, isWide: isWide, isBroad: isBroad,
                                    marksRuledOut: game.preferences.marksRuledOutPaints
                                ) { game.perform($0) }
                            }
                        }
                        if !isPinned { footer }
                    }
                    .padding(20)
                    .frame(maxWidth: 1_100)
                    .frame(maxWidth: .infinity)
                }
                // Each part of a landfall starts at the top of its page.
                .id("\(sailing.voyage.stop) \(sailing.voyage.phase)")
                .onChange(of: focus, initial: true) {
                    guard focus != .none, focus != .card, focus != .commit else { return }
                    withAnimation { scroll.scrollTo(focus, anchor: .center) }
                }
            }
            if isPinned { footer }
        }
        .environment(\.guideFocus, focus)
        .onGeometryChange(for: CGSize.self) {
            $0.size
        } action: {
            size = $0
        }
        .onChange(of: game.notice) {
            if let notice = game.notice { AccessibilityNotification.Announcement(notice).post() }
        }
    }

    private var focus: GuideFocus { game.guideStep?.focus ?? .none }

    private var header: some View {
        HStack(spacing: 12) {
            if game.mayLeave {
                Button {
                    game.leave()
                } label: {
                    let label = Label("Home", systemImage: "chevron.backward")
                    Group {
                        if typeSize.isAccessibilitySize { label.labelStyle(.iconOnly) } else { label }
                    }
                    .frame(minWidth: 44, minHeight: 44, alignment: .leading)
                    .contentShape(.rect)
                }
                .buttonStyle(StillButtonStyle())
                .accessibilityIdentifier("leave")
            }
            Spacer(minLength: 0)
            if !typeSize.isAccessibilitySize {
                whereabouts
                Spacer(minLength: 0)
            }
            Label("\(sailing.voyage.stamps)", systemImage: "envelope")
                .monospacedDigit()
                .accessibilityLabel("Stamps left: \(sailing.voyage.stamps)")
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 8)
    }

    /// Where the voyage is, and whose desk this is. Large text needs the whole width for it, so there it heads the page.
    private var whereabouts: some View {
        VStack(alignment: typeSize.isAccessibilitySize ? .leading : .center, spacing: 0) {
            Text(title).font(.name)
            Text("You are the \(Phrases.role(sailing.seat))").font(.caption).foregroundStyle(Palette.quiet)
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
    }

    private var title: String {
        switch sailing.voyage.charter.kind {
        case .voyage: Phrases.stop(sailing.voyage.stop)
        case .packet: "Today’s Packet"
        case .lesson: "Your First Voyage"
        }
    }

    private var footer: some View {
        VStack(spacing: 12) {
            CardView(
                card: sailing.voyage.card, isStrip: !isWide && !typeSize.isAccessibilitySize, isSmall: isShort,
                chosen: sailing.draft.references,
                choose: canChooseFromCard ? { game.perform(.reference($0)) } : nil
            )
            .pointed(at: .card)
            if let step = game.guideStep {
                GuideCard(step: step, notice: game.notice) { game.continueGuide() }
                commitButton
            } else if isShort {
                HStack(spacing: 20) {
                    instruction.frame(maxWidth: .infinity, alignment: .leading)
                    commitButton
                }
            } else {
                instruction
                commitButton
            }
        }
        .frame(maxWidth: 1_060)
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity)
        .background(Palette.ground)
        .overlay(alignment: .top) { if isPinned { Rectangle().fill(Palette.rule).frame(height: 0.5) } }
    }

    private var instruction: some View {
        Text(game.notice ?? trouble ?? Phrases.instruction(sailing))
            .font(.subheadline)
            .foregroundStyle(game.notice == nil ? Palette.quiet : Palette.ink)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityIdentifier("instruction")
    }

    private var canChooseFromCard: Bool { sailing.draft.relation != nil && sailing.isPlayersTurn }

    @ViewBuilder
    private var commitButton: some View {
        if sailing.isBotsTurn {
            ProgressView().frame(minHeight: 44).accessibilityLabel(Phrases.instruction(sailing))
        } else if isUnveiled || sailing.isPlayersTurn, game.guideStep?.task != .read {
            Button {
                game.perform(isUnveiled ? .sailOn : .commit)
            } label: {
                Text(Phrases.commit(sailing)).frame(maxWidth: isWide ? 280 : .infinity)
            }
            .buttonStyle(InkButtonStyle())
            .disabled(!isUnveiled && !sailing.canCommit)
            .keyboardShortcut(.defaultAction)
            .pointed(at: .commit)
            .accessibilityIdentifier("commit")
        }
    }
}

/// What the guide says now.
struct GuideCard: View {
    let step: GuideStep
    let notice: String?
    let onContinue: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(step.text)
                .font(.body)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("guide-text")
            if let notice, notice != step.text {
                Text(notice).font(.subheadline.weight(.semibold)).fixedSize(horizontal: false, vertical: true)
            }
            if step.task == .read {
                Button("Continue", action: onContinue)
                    .buttonStyle(InkButtonStyle())
                    .keyboardShortcut(.defaultAction)
                    .accessibilityIdentifier("guide-continue")
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
        .sheet()
        .overlay { RoundedRectangle(cornerRadius: 3).strokeBorder(Palette.ink, lineWidth: 1.5) }
        .onChange(of: step, initial: true) { AccessibilityNotification.Announcement(step.text).post() }
    }
}

/// The three specimens, with how far the work on each has come.
struct SpecimenTabs: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let sailing: Sailing
    let perform: (Deed) -> Void

    /// Large text has no room for three names side by side, so there each specimen has a row.
    private var isLarge: Bool { typeSize.isAccessibilitySize }

    var body: some View {
        let tabs = isLarge ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
        let tab = isLarge ? AnyLayout(HStackLayout(spacing: 12)) : AnyLayout(VStackLayout(spacing: 6))
        tabs {
            ForEach(0..<Charter.specimens, id: \.self) { index in
                let isOn = sailing.draft.inView == index
                Button {
                    perform(.look(at: index))
                } label: {
                    tab {
                        Swatch(number: shown(index), height: 26).frame(minWidth: 56)
                        HStack(spacing: 4) {
                            Text(Phrases.specimen(index)).multilineTextAlignment(.center)
                            if isReady(index) { Image(systemName: "checkmark") }
                        }
                        .font(.subheadline)
                        .layoutPriority(1)
                    }
                    .padding(6)
                    .frame(maxWidth: .infinity)
                    .background(isOn ? Palette.paper : .clear, in: .rect(cornerRadius: 3))
                    .overlay {
                        RoundedRectangle(cornerRadius: 3).strokeBorder(isOn ? Palette.ink : Palette.rule, lineWidth: isOn ? 2 : 1)
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(StillButtonStyle())
                .accessibilityLabel(Phrases.specimen(index) + (isReady(index) ? ", ready" : ""))
                .accessibilityAddTraits(isOn ? .isSelected : [])
                .accessibilityIdentifier("specimen-\(index)")
            }
        }
        .pointed(at: .specimens)
    }

    /// The Collector sees the true color, and the Curator the paint they have chosen.
    private func shown(_ index: Int) -> Int? {
        sailing.seat == .collector ? sailing.voyage.landfall.specimens[index] : sailing.draft.paints[index]
    }

    private func isReady(_ index: Int) -> Bool {
        switch sailing.voyage.phase {
        case .writing: !sailing.draft.lines[index].isEmpty && sailing.seat == .collector
        case .asking: sailing.draft.inquiries[index] != nil
        case .answering: sailing.draft.answers[index] != nil
        case .printing: sailing.draft.paints[index] != nil && sailing.draft.names[index] != nil
        case .unveiled, .home: false
        }
    }
}

/// Shown while the device changes hands, so that neither player sees the other's desk.
struct PassView: View {
    let game: Game
    let sailing: Sailing

    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "envelope").font(.system(size: 56, weight: .light)).accessibilityHidden(true)
            Text("Pass the device to the \(Phrases.role(sailing.seat))").font(.heading).multilineTextAlignment(.center)
            Text(
                sailing.seat == .collector
                    ? "You see the true colors. Don’t show them to the Curator."
                    : "You have the book and the paint box."
            )
            .foregroundStyle(Palette.quiet)
            .multilineTextAlignment(.center)
            Button("I Am the \(Phrases.role(sailing.seat))") { game.takeOver() }
                .buttonStyle(InkButtonStyle())
                .keyboardShortcut(.defaultAction)
                .accessibilityIdentifier("take-over")
            Button("Home") { game.leave() }.buttonStyle(InkButtonStyle(isPlain: true))
        }
        .padding(32)
        .frame(maxWidth: 480)
    }
}
