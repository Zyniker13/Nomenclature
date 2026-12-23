import Testing

@testable import Desk

@MainActor
@Suite("Launch age check")
struct LaunchAgeCheckTests {
    @Test("Nothing is finished before the check has run")
    func startsUnfinished() {
        #expect(!LaunchAgeCheck().isFinished)
    }

    @Test("The check finishes after the answer, not before")
    func finishesAfterTheAnswer() async {
        let check = LaunchAgeCheck()
        let (answers, answer) = AsyncStream<Void>.makeStream()
        check.start {
            for await _ in answers { break }
            return true
        }
        await Task.yield()
        #expect(!check.isFinished)
        answer.yield()
        await check.waitUntilFinished()
        #expect(check.isFinished)
    }

    @Test("Several windows ask once, and a later activation doesn't ask again")
    func asksOnce() async {
        let check = LaunchAgeCheck()
        var asked = 0
        for _ in 0..<3 {
            check.start {
                asked += 1
                return true
            }
        }
        await check.waitUntilFinished()
        check.start {
            asked += 1
            return true
        }
        await Task.yield()
        #expect(asked == 1)
    }

    @Test("With no window to ask from, the game goes on and the next activation asks")
    func asksAgainWithoutAWindow() async {
        let check = LaunchAgeCheck()
        check.start { false }
        await check.waitUntilFinished()
        #expect(check.isFinished)
        await withCheckedContinuation { asked in
            check.start {
                asked.resume()
                return true
            }
        }
    }

    @Test("Skipping finishes at once and releases everyone waiting")
    func skipReleasesWaiters() async {
        let check = LaunchAgeCheck()
        let waiting = (0..<3).map { _ in Task { await check.waitUntilFinished() } }
        await Task.yield()
        check.skip()
        for waiter in waiting { await waiter.value }
        #expect(check.isFinished)
    }

    @Test("A skip can't cut short a question already on screen")
    func skipLeavesAnOpenQuestion() async {
        let check = LaunchAgeCheck()
        let (answers, answer) = AsyncStream<Void>.makeStream()
        check.start {
            for await _ in answers { break }
            return true
        }
        check.skip()
        #expect(!check.isFinished)
        answer.yield()
        await check.waitUntilFinished()
    }
}
