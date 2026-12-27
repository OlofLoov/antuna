import AntennaCore
import Testing

struct HeldPressTests {
    @Test("tvos-shell/one-press-does-one-thing the release of a hold is not also a click")
    func releaseOfAHold() {
        var press = HeldPress()
        let start = ContinuousClock.now
        let plainClick = press.takeRelease(at: start)
        press.held(at: start)
        let release = press.takeRelease(at: start + .milliseconds(400))
        let nextClick = press.takeRelease(at: start + .milliseconds(600))
        #expect(!plainClick, "a click with no hold is a click")
        #expect(release, "the release of the hold")
        #expect(!nextClick, "the next click is a click again")
    }

    @Test("tvos-shell/one-press-does-one-thing a click long after a hold is a click")
    func clickAfterTheWindow() {
        var press = HeldPress()
        let start = ContinuousClock.now
        press.held(at: start)
        let late = press.takeRelease(at: start + HeldPress.releaseWindow)
        #expect(!late)
    }

    /// Holding forward 10 for three seconds started a scan, and the release,
    /// 2.5 seconds after the hold began, counted as a tap and stepped the speed.
    @Test(
        "player-controls-and-playback-errors/fast-forward-and-rewind-in-a-movie-or-episode the release of a 3 second hold on a button is not a tap"
    )
    func longHoldOnAButton() {
        var press = HeldPress(remembersUntilRelease: true)
        let start = ContinuousClock.now
        press.held(at: start + .milliseconds(500))
        let release = press.takeRelease(at: start + .seconds(3))
        let nextTap = press.takeRelease(at: start + .seconds(4))
        #expect(release, "the release of the hold")
        #expect(!nextTap, "the next tap is a tap")
    }
}
