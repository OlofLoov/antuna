import AntennaCore
import Foundation
import Testing

/// Fast-forward and rewind in a movie or episode, on a clock the test moves.
@Suite struct TitleScanTests {
    let start = ContinuousClock.now
    let length = Duration.seconds(90 * 60)

    private func at(_ seconds: Double) -> ContinuousClock.Instant {
        start + .milliseconds(Int64(seconds * 1000))
    }

    @Test(
        "player-controls-and-playback-errors/fast-forward-and-rewind-in-a-movie-or-episode the time runs at the speed from where it began")
    func runsAtTheSpeed() {
        let forward = TitleScan(forward: true, from: .seconds(724), length: length, at: start)
        #expect(forward.speed == 2)
        #expect(forward.isForward)
        #expect(forward.time(at: start) == .seconds(724))
        #expect(forward.time(at: at(5)) == .seconds(734))
        let back = TitleScan(forward: false, from: .seconds(724), length: length, at: start)
        #expect(back.speed == -2)
        #expect(back.rate == 2)
        #expect(back.time(at: at(5)) == .seconds(714))
        #expect(back.origin == .seconds(724))
    }

    @Test(
        "player-controls-and-playback-errors/fast-forward-and-rewind-in-a-movie-or-episode steps climb to 4x, pass from 2x forward to 2x back and hold at the ends"
    )
    func ladder() {
        var scan = TitleScan(forward: true, from: .seconds(600), length: length, at: start)
        var speeds: [Int] = []
        for _ in 0..<3 {
            scan.step(forward: true, at: start)
            speeds.append(scan.speed)
        }
        #expect(speeds == [3, 4, 4])
        speeds = []
        for _ in 0..<6 {
            scan.step(forward: false, at: start)
            speeds.append(scan.speed)
        }
        #expect(speeds == [3, 2, -2, -3, -4, -4], "no 1x and no stop between the directions")
        #expect(TitleScan.ladder == [-4, -3, -2, 2, 3, 4])
    }

    @Test("player-controls-and-playback-errors/fast-forward-and-rewind-in-a-movie-or-episode a step keeps the time where it is")
    func stepKeepsTheTime() {
        var scan = TitleScan(forward: true, from: .seconds(600), length: length, at: start)
        scan.step(forward: true, at: at(10))
        #expect(scan.time(at: at(10)) == .seconds(620), "20 seconds at 2x, no jump at the change")
        #expect(scan.time(at: at(12)) == .seconds(626), "then 3x")
        scan.step(forward: false, at: at(12))
        scan.step(forward: false, at: at(12))
        #expect(scan.time(at: at(14)) == .seconds(622), "2x back from 626")
    }

    @Test("player-controls-and-playback-errors/fast-forward-and-rewind-in-a-movie-or-episode the scan stops at the end and at the start")
    func ends() {
        let forward = TitleScan(forward: true, from: length - .seconds(10), length: length, at: start)
        #expect(forward.end(at: at(4)) == nil)
        #expect(forward.end(at: at(5)) == .end)
        #expect(forward.time(at: at(60)) == length, "never past the end")
        let back = TitleScan(forward: false, from: .seconds(10), length: length, at: start)
        #expect(back.end(at: at(4)) == nil)
        #expect(back.end(at: at(5)) == .start)
        #expect(back.time(at: at(60)) == .zero, "never before the start")
        let unknown = TitleScan(forward: true, from: .seconds(10), length: nil, at: start)
        #expect(unknown.end(at: at(3600)) == nil, "no length, no end")
        #expect(unknown.time(at: at(5)) == .seconds(20))
    }

    @Test(
        "player-controls-and-playback-errors/fast-forward-and-rewind-in-a-movie-or-episode one move at a time, half a second after the last landed, to the newest time"
    )
    func pace() {
        var scan = TitleScan(forward: true, from: .seconds(600), length: length, at: start)
        #expect(scan.nextMove(at: at(0.25)) == nil, "the title is at the origin already")
        #expect(scan.nextMove(at: at(0.5)) == .seconds(601))
        #expect(scan.nextMove(at: at(1)) == nil, "not while it is on its way")
        scan.moveLanded(showing: .seconds(601), at: at(1))
        #expect(scan.nextMove(at: at(1.25)) == nil, "the picture stays half a second")
        #expect(scan.nextMove(at: at(1.5)) == .seconds(603), "the newest time, not each one missed")
        scan.moveLanded(showing: .seconds(603), at: at(1.5))
        #expect(scan.nextMove(at: at(1.75)) == nil)
        #expect(scan.nextMove(at: at(2)) == .seconds(604))
        #expect(TitleScan.moveEvery == .milliseconds(500))
    }

    /// The owner saw the badge and the time run on while the picture stood
    /// still: the time came from the clock, not from the picture.
    @Test(
        "player-controls-and-playback-errors/fast-forward-and-rewind-in-a-movie-or-episode the shown time is the picture's, even when a move is slow"
    )
    func shownIsThePicture() {
        var scan = TitleScan(forward: true, from: .seconds(600), length: length, at: start)
        #expect(scan.shown == .seconds(600))
        #expect(scan.nextMove(at: at(0.5)) == .seconds(601))
        #expect(scan.shown == .seconds(600), "nothing new shows while the move is on its way")
        // A slow server: the move takes three seconds and lands on the keyframe before the time.
        scan.moveLanded(showing: .seconds(596), at: at(3.5))
        #expect(scan.shown == .seconds(596))
        #expect(scan.time(at: at(3.5)) == .seconds(607), "the time asked for keeps the speed")
        #expect(scan.nextMove(at: at(4)) == .seconds(608))
        scan.moveLanded(showing: .seconds(-1), at: at(4.2))
        #expect(scan.shown == .zero, "never before the start")
    }

    @Test("player-controls-and-playback-errors/fast-forward-and-rewind-in-a-movie-or-episode no move when the time stands at an end")
    func noMoveAtAnEnd() {
        var scan = TitleScan(forward: false, from: .seconds(1), length: length, at: start)
        #expect(scan.nextMove(at: at(1)) == .zero)
        scan.moveLanded(showing: .zero, at: at(1))
        #expect(scan.nextMove(at: at(2)) == nil, "the time has not changed")
    }

    @Test(
        "player-controls-and-playback-errors/fast-forward-and-rewind-in-a-movie-or-episode the badge names the speed and VoiceOver the direction"
    )
    func text() {
        var scan = TitleScan(forward: true, from: .seconds(600), length: length, at: start)
        #expect(scan.badge(.english) == "2×")
        #expect(scan.spoken(.english) == "Fast-forwarding at 2 times speed")
        scan.step(forward: false, at: start)
        scan.step(forward: false, at: start)
        #expect(scan.badge(.english) == "3×")
        #expect(scan.spoken(.english) == "Rewinding at 3 times speed")
    }
}
