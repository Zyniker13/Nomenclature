import Foundation
import Observation
import Partners
import Voyage

/// A moment the app may mark with a sound or a tap.
public enum Cue: String, CaseIterable, Sendable {
    case pen, refused, posted, unveiled, triumph
}

/// The whole game behind the app's screens: the logbook, and the game on the table. Screens read it and call it.
@MainActor
@Observable
public final class Game {
    public private(set) var logbook: Logbook
    /// The game on the table. With none, the player is at home.
    public private(set) var sailing: Sailing?
    /// Why the last deed was refused, until the next one.
    public private(set) var notice: String?
    /// Counts cues, so that the same one twice in a row is still a change.
    public private(set) var cues = 0
    public private(set) var cue = Cue.pen
    /// True when the last change could not be saved.
    public private(set) var isUnsaved = false

    /// Which of the far voyages is on the table, if one is.
    public private(set) var farID: String?
    /// Called when a move on a far voyage may have to be sent.
    @ObservationIgnored var didWriteFar: @MainActor () -> Void = {}
    @ObservationIgnored private let file: LogbookFile
    @ObservationIgnored private let now: @MainActor () -> Date
    @ObservationIgnored private let newSeed: @MainActor () -> UInt64

    public init(
        file: LogbookFile, now: @escaping @MainActor () -> Date = { Date() },
        newSeed: @escaping @MainActor () -> UInt64 = { UInt64.random(in: 1...UInt64.max) }
    ) {
        self.file = file
        self.now = now
        self.newSeed = newSeed
        logbook = file.read()
    }

    public var today: Day { Day(now()) }

    public var preferences: Preferences {
        get { logbook.preferences }
        set {
            logbook.preferences = newValue
            save()
        }
    }

    // MARK: - Beginning and leaving

    /// Opens the guide for someone who has never played. Call it once the launch age check is over.
    public func openGuideIfNeeded() {
        if sailing == nil, logbook.needsGuide { startGuide() }
    }

    public func startGuide() { put(.guided()) }

    /// A new player has to finish the guide. Someone who chose to see it again may leave.
    public var mayLeave: Bool { sailing?.company != .guide || !logbook.needsGuide }

    public func startAlone(as role: Role) {
        put(Sailing(voyage: Voyage(seed: newSeed()), company: .bot(playerSits: role, preferences.skill)))
    }

    public func startTogether() { put(Sailing(voyage: Voyage(seed: newSeed()), company: .sameRoom)) }

    /// Opens today's packet, or goes on with it. Everyone has the same colors and the same partner.
    public func openPacket() {
        let day = today
        guard logbook.packet(on: day) == nil else { return }
        let fresh = Sailing(
            voyage: Voyage(seed: day.packetSeed, charter: .packet), company: .bot(playerSits: .curator, .seasoned))
        put(logbook.openPacket(on: day) ?? fresh)
    }

    /// Puts a far voyage on the table.
    public func openFar(_ id: String) {
        guard let far = logbook.far[id], !far.isHome else { return }
        farID = id
        sailing = far.sailing
        notice = nil
    }

    public func resume() {
        if let current = logbook.current { put(current) }
    }

    /// Goes home. The game stays in the logbook.
    public func leave() {
        guard mayLeave else { return }
        sailing = nil
        farID = nil
        notice = nil
    }

    // MARK: - Partners far away

    /// Deals a new far voyage, unless this device has dealt it already.
    func beginFar(_ id: String) {
        guard logbook.far[id] == nil else { return }
        logbook.far[id] = FarVoyage(id: id, seed: newSeed())
        save()
    }

    func receiveFar(_ parcel: Parcel, for id: String, as seat: Role) throws(Parcel.Problem) {
        let before = logbook.far[id]
        var far = before
        if far == nil { far = try FarVoyage(id: id, seat: seat, parcel: parcel) } else { try far?.receive(parcel) }
        guard let far, far != before else { return }
        logbook.far[id] = far
        guard farID == id, sailing != far.sailing else {
            save()
            return
        }
        put(far.sailing)
        give(far.sailing.voyage.phase == .unveiled ? .unveiled : .posted)
    }

    /// Lets go of finished voyages that the post office no longer lists.
    func forgetFinished(except listed: Set<String>) {
        let done = logbook.far.values.filter { $0.isHome && !listed.contains($0.id) && $0.id != farID }
        guard !done.isEmpty else { return }
        for far in done { logbook.far[far.id] = nil }
        save()
    }

    func forgetFar(_ id: String) {
        if farID == id { leave() }
        logbook.far[id] = nil
        save()
    }

    // MARK: - Playing

    public func perform(_ deed: Deed) {
        guard var changed = sailing else { return }
        var far = farID.flatMap { logbook.far[$0] }
        do throws(DeskProblem) {
            if far != nil { try far?.perform(deed) } else { try changed.perform(deed) }
        } catch {
            notice = Phrases.problem(error, card: changed.voyage.card)
            give(.refused)
            return
        }
        let isMove = deed == .commit || deed == .sailOn
        if let far {
            logbook.far[far.id] = far
            changed = far.sailing
        }
        put(changed)
        if far != nil, isMove { didWriteFar() }
        if changed.voyage.phase == .home {
            give(changed.voyage.standing >= .fellow ? .triumph : .unveiled)
        } else {
            give(changed.voyage.phase == .unveiled ? .unveiled : isMove ? .posted : .pen)
        }
    }

    /// Lets a bot make its move, if it has one to make.
    public func letPartnerMove() {
        guard var changed = sailing, changed.isBotsTurn else { return }
        changed.letPartnerMove()
        put(changed)
        give(changed.voyage.phase == .unveiled ? .unveiled : .posted)
    }

    public func takeOver() { change { $0.takeOver() } }

    public func continueGuide() {
        change { $0.continueGuide() }
        guard sailing?.guide?.isFinished == true else { return }
        logbook.hasFinishedGuide = true
        sailing = nil
        save()
    }

    /// The step to show now. While the partner is at work it waits, because it speaks of what they did.
    public var guideStep: GuideStep? {
        guard let sailing, let guide = sailing.guide, !guide.isFinished, !sailing.isBotsTurn else { return nil }
        return guide.step
    }

    private func change(_ body: (inout Sailing) -> Void) {
        guard var changed = sailing else { return }
        body(&changed)
        put(changed)
    }

    private func put(_ changed: Sailing) {
        if case .far = changed.company {} else { farID = nil }
        sailing = changed
        notice = nil
        logbook.keep(changed, on: today)
        save()
    }

    private func give(_ cue: Cue) {
        self.cue = cue
        cues += 1
    }

    private func save() {
        do {
            try file.write(logbook)
            isUnsaved = false
        } catch { isUnsaved = true }
    }
}
