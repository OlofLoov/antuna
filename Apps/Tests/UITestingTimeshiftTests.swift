import Foundation
import Testing

@testable import Antenna

/// The scripted buffer behind `UITESTING_TIMESHIFT`. Tooling for the
/// timeshift UI tests, so these tests cite no requirement.
@MainActor
@Suite struct UITestingTimeshiftTests {
    /// On a busy runner the main thread stalled for seconds between ticks,
    /// the playhead fell more than ten seconds behind, and a channel playing
    /// at live read "1 min behind".
    @Test func playingStaysAtLiveWhenTicksComeLate() async throws {
        let (buffer, clock) = Self.loaded()
        buffer.play()
        clock.now += 5
        try await Task.sleep(for: .milliseconds(400))
        #expect(clock.now.timeIntervalSince(buffer.playhead) == 0)
        buffer.stop()
    }

    @Test func pausedFallsBehindByTheTimePaused() async throws {
        let (buffer, clock) = Self.loaded()
        buffer.play()
        clock.now += 2
        buffer.pause()
        clock.now += 3
        try await Task.sleep(for: .milliseconds(400))
        #expect(clock.now.timeIntervalSince(buffer.playhead) == 3)
        buffer.play()
        clock.now += 4
        try await Task.sleep(for: .milliseconds(400))
        #expect(clock.now.timeIntervalSince(buffer.playhead) == 3)
        buffer.stop()
    }

    private final class Clock {
        var now = Date(timeIntervalSince1970: 1_800_000_000)
    }

    private static func loaded() -> (UITestingTimeshift, Clock) {
        let buffer = UITestingTimeshift()
        let clock = Clock()
        buffer.clock = { clock.now }
        buffer.loaded(script: .buffer)
        return (buffer, clock)
    }
}
