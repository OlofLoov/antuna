import CoreMedia
import Testing

@testable import AntennaDemux

/// What a reconnected live run drops of what was shown before the drop.
@Suite struct ShownSkipTests {
    static func time(_ seconds: Double) -> CMTime {
        CMTime(seconds: seconds, preferredTimescale: 90_000)
    }

    /// `skip.drops`, outside `#expect`, which cannot mutate.
    func drop(
        _ skip: inout ShownSkip, time: CMTime, watched: Bool, ends: Bool, now: ContinuousClock.Instant = .now
    ) -> Bool {
        skip.drops(time: time, watched: watched, ends: ends, now: now)
    }

    @Test("playback-engine/a-reconnect-never-goes-back packets up to the moment shown go, the next keyframe after it starts")
    func dropsWhatWasShown() {
        var skip = ShownSkip(through: Self.time(100))
        let now = ContinuousClock.now
        #expect(drop(&skip, time: Self.time(90), watched: true, ends: true, now: now))
        #expect(drop(&skip, time: Self.time(100), watched: true, ends: true, now: now))
        // Subtitles and sound before the moment go too.
        #expect(drop(&skip, time: Self.time(95), watched: false, ends: false, now: now))
        // Sound after the moment is kept and waits for the picture.
        #expect(!drop(&skip, time: Self.time(100.2), watched: true, ends: false, now: now))
        #expect(!skip.isOver)
        #expect(!drop(&skip, time: Self.time(101), watched: true, ends: true, now: now))
        #expect(skip.isOver)
        #expect(!drop(&skip, time: Self.time(50), watched: true, ends: true, now: now))
    }

    @Test(
        "playback-engine/a-reconnect-never-goes-back a new connection later than the moment, or far before it, plays as it comes",
        arguments: [101.0, 100 - 121.0, 95_000.0])
    func otherTimelines(first: Double) {
        var skip = ShownSkip(through: Self.time(100))
        #expect(!drop(&skip, time: Self.time(first), watched: true, ends: true))
        #expect(skip.isOver)
    }

    @Test("playback-engine/a-reconnect-never-goes-back a skip that waits past its patience plays what comes")
    func patience() {
        var skip = ShownSkip(through: Self.time(100))
        let start = ContinuousClock.now
        #expect(drop(&skip, time: Self.time(80), watched: true, ends: true, now: start))
        #expect(drop(&skip, time: Self.time(81), watched: true, ends: true, now: start + .seconds(3)))
        #expect(!drop(&skip, time: Self.time(82), watched: true, ends: true, now: start + ShownSkip.patience))
        #expect(skip.isOver)
    }

    @Test("playback-engine/a-reconnect-never-goes-back packets before the first timed picture or sound are kept")
    func waitsForATimedPacket() {
        var skip = ShownSkip(through: Self.time(100))
        #expect(!drop(&skip, time: .invalid, watched: true, ends: true))
        #expect(!drop(&skip, time: Self.time(90), watched: false, ends: false))
        #expect(drop(&skip, time: Self.time(90), watched: true, ends: true))
    }
}
