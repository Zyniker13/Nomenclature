import Observation

/// Where the launch age check stands: the state app store age laws have every app ask Apple, at launch, whether an age
/// check applies to this player. Anything that puts its own screen up at launch, such as a first-run tutorial, waits for
/// `isFinished`, so it never competes with Apple's sheet.
///
/// The check finishes on every path: answered, declined, not required here, or not available. The age range itself never
/// reaches the game; there is nothing here to read but whether the check is over.
@MainActor
@Observable
public final class LaunchAgeCheck {
    /// The app's one check. Every window shares it, so the player is asked at most once per launch.
    public static let shared = LaunchAgeCheck()

    /// True once the check is over for this launch, whatever the answer was.
    public private(set) var isFinished = false

    private enum Progress { case waiting, asking, asked }
    @ObservationIgnored private var progress = Progress.waiting
    @ObservationIgnored private var waiters: [CheckedContinuation<Void, Never>] = []

    public init() {}

    /// Asks once per launch. `ask` returns false when it had no window to ask from: the game goes on, and the next call
    /// asks again. The question outlives the view that started it, so closing a window doesn't lose the answer.
    public func start(_ ask: @escaping @MainActor () async -> Bool) {
        guard progress == .waiting else { return }
        progress = .asking
        Task {
            progress = await ask() ? .asked : .waiting
            finish()
        }
    }

    /// Finishes without asking, where Apple's check can't run.
    public func skip() {
        guard progress == .waiting else { return }
        finish()
    }

    /// Returns once the check is over, or at once when it already is.
    public func waitUntilFinished() async {
        if isFinished { return }
        await withCheckedContinuation { waiters.append($0) }
    }

    private func finish() {
        guard !isFinished else { return }
        isFinished = true
        let waiting = waiters
        waiters = []
        for waiter in waiting { waiter.resume() }
    }
}
