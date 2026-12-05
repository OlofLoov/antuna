import AntennaCore
import AntennaTestSupport
import CoreMedia
import Foundation
import Testing

@testable import AntennaDemux

/// A live channel whose sound comes later in the bytes than the pictures it
/// plays with, as broadcast muxers send it, starts with its sound in step.
@MainActor
@Suite(.serialized, .timeLimit(.minutes(1))) struct DemuxSoundSyncTests {
    /// sound-muxed-late.ts is channel.ts, six seconds, with each sound packet
    /// moved about 0.8 seconds of pictures later in the bytes.
    static let fixture = "sound-muxed-late.ts"

    @Test(
        "playback-engine/sound-and-picture-start-in-step the clock never runs past the sound queued",
        arguments: [false, true])
    func soundIsQueuedBeforeItsTime(liveBuffer: Bool) async throws {
        let server = try FixtureServer()
        let base = try await server.start()
        // Sent at about the pace it plays, as a channel sends from the live
        // edge: 197 kB for six seconds.
        await server.always("/\(Self.fixture)", .paced(bytesPerSecond: 40_000))
        let store = TimeshiftStore(root: FileManager.default.temporaryDirectory.appending(path: "timeshift-\(UUID().uuidString)"))
        var options = PlaybackOptions(isLive: true)
        if liveBuffer { options.timeshift = TimeshiftRequest(store: store, limits: .standard(for: .mac), files: DiskTimeshiftFiles()) }
        let engine = DemuxEngine(log: { _ in })
        try await engine.load(base.appending(path: Self.fixture), options: options)
        await engine.play()
        let start = try #require(engine.current?.start?.startTime)

        // The worst distance, in the first second the clock runs, from the
        // clock back to the newest sound the run queued for the audio
        // renderer. Sound that reaches the renderer after its time plays
        // late, behind the picture. Later on, a test machine under load can
        // send slower than the pace, which no start can make up for.
        var behind = -Double.infinity
        let end = ContinuousClock.now + .seconds(3)
        while ContinuousClock.now < end {
            try await Task.sleep(for: .milliseconds(20))
            guard engine.synchronizer.rate > 0, let current = engine.current else { continue }
            let clock = engine.synchronizer.currentTime()
            guard clock > start else { continue }
            guard CMTimeSubtract(clock, start).seconds < 1 else { break }
            let sound = current.audioFeed.lastPushed
            behind = max(behind, sound.isNumeric ? CMTimeSubtract(clock, sound).seconds : .infinity)
        }
        #expect(behind > -.infinity, "the clock never ran")
        #expect(behind <= 0, "the clock ran \(behind) s past the sound queued")
        await engine.stop()
        await server.stop()
        try? FileManager.default.removeItem(at: store.root)
    }
}
