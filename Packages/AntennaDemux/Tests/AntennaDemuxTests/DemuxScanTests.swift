import AntennaCore
import AntennaTestSupport
import CoreMedia
import Foundation
import Testing

@testable import AntennaDemux

/// Fast-forward and rewind on the FFmpeg path, and skips after a pause
/// during a reconnect. The owner saw the badge and the time run on over a
/// picture that did not change, and had to wait between skips.
@MainActor
@Suite(.serialized, .timeLimit(.minutes(1))) struct DemuxScanTests {
    /// `sparse-keyframes.mkv` has keyframes at 0, 10 and 20 seconds. A move
    /// to the exact time decoded up to 10 seconds of hidden pictures, and
    /// the next move half a second later flushed them before one showed.
    @Test(
        "player-controls-and-playback-errors/fast-forward-and-rewind-in-a-movie-or-episode a step starts on the keyframe, nothing hidden"
    )
    func stepStartsOnTheKeyframe() async throws {
        let url = try FixtureServer.fixtures().appending(path: "sparse-keyframes.mkv")
        let reference = try await PictureCheck.run(url)
        for (target, keyframe) in [(13.0, 10.0), (23.0, 20.0), (4.0, 0.0)] {
            let step = try await PictureCheck.run(url, startAt: CMTime(seconds: target, preferredTimescale: 90000), landsOnKeyframe: true)
            #expect(step.hidden == 0, "step to \(target) decodes nothing hidden")
            let first = try #require(step.pictures.first, "step to \(target) shows a picture")
            #expect(abs(first.time.seconds - keyframe) < 0.1, "step to \(target) shows \(first.time.seconds) first")
            #expect(PictureCheck.damaged(step, against: reference).isEmpty, "step to \(target) shows clean pictures")
        }
        let exact = try await PictureCheck.run(url, startAt: CMTime(seconds: 13, preferredTimescale: 90000))
        #expect(exact.hidden > 0, "a skip still decodes up to the time asked")
    }

    @Test(
        "player-controls-and-playback-errors/fast-forward-and-rewind-in-a-movie-or-episode paused steps land on keyframes"
    )
    func stepsLandOnKeyframes() async throws {
        let harness = try await ScanHarness()
        try await harness.engine.load(harness.url("sparse-keyframes.mkv"))
        await harness.engine.play()
        #expect(await eventually { harness.engine.state == .playing })
        await harness.engine.pause()
        let position = Recorded(await harness.engine.position())
        // Steps of a scan forward, then back, half a second apart.
        for (target, keyframe) in [(12.0, 10.0), (22.0, 20.0), (15.0, 10.0), (4.0, 0.0), (21.0, 20.0)] {
            let landed = try await harness.engine.seekToKeyframe(near: .seconds(target))
            #expect(abs(landed.inSeconds - keyframe) < 0.1, "step to \(target) landed at \(landed), log \(harness.lines.values)")
            #expect(
                await eventually { abs((position.values.last?.time.inSeconds ?? -1) - keyframe) < 0.1 }, "the position is the picture's")
            #expect(harness.engine.state == .paused, "no sound while it scans")
            try await Task.sleep(for: .milliseconds(500))
        }
        position.cancel()
        await harness.stop()
    }

    @Test(
        "playback-engine/films-read-ahead-to-disk steps of fast-forward within what a film read ahead ask the server for nothing"
    )
    func stepsWithinTheReadAhead() async throws {
        let harness = try await ScanHarness()
        try await harness.engine.load(harness.url("channel.mkv"), options: PlaybackOptions(isLive: false))
        await harness.engine.play()
        #expect(await eventually { harness.engine.state == .playing })
        let film = try #require(harness.engine.film)
        #expect(await eventually { film.held.upperBound == film.length })
        await harness.engine.pause()
        let asked = await harness.server.requests(for: "/channel.mkv").count
        for target in [1.0, 2, 3, 4, 5, 3, 1] {
            _ = try await harness.engine.seekToKeyframe(near: .seconds(target))
        }
        try await harness.engine.seek(to: .seconds(2))
        #expect(await harness.server.requests(for: "/channel.mkv").count == asked, "log \(harness.lines.values)")
        #expect(harness.engine.film === film)
        await harness.stop()
    }

    /// A pause while reconnecting set the engine to reopen on play, and a
    /// skip did not clear it, so play went back to where the film was opened.
    @Test(
        "player-controls-and-playback-errors/move-around-in-a-movie-or-episode a skip after a pause during a reconnect plays from the skip"
    )
    func skipAfterAPauseDuringAReconnect() async throws {
        // Reconnects wait far longer than the test, so the film stays reconnecting until it pauses.
        let harness = try await ScanHarness(sleep: { try await Task.sleep(for: $0 * 100) })
        let position = Recorded(await harness.engine.position())
        try await harness.engine.load(harness.url("channel.mkv"))
        await harness.engine.play()
        #expect(await eventually(timeout: .seconds(10)) { (position.values.last?.time.inSeconds ?? 0) > 1 })
        harness.engine.dropped(.stoppedSendingData)
        #expect(await eventually { if case .reconnecting = harness.engine.state { true } else { false } })
        await harness.engine.pause()
        #expect(harness.engine.state == .paused)
        try await harness.engine.seek(to: .seconds(4))
        let before = position.values.count
        await harness.engine.play()
        #expect(await eventually(timeout: .seconds(10)) { harness.engine.state == .playing }, "log \(harness.lines.values)")
        let after = { position.values.dropFirst(before).filter { $0.duration != nil } }
        #expect(await eventually { after().count >= 2 })
        let earliest = after().map(\.time.inSeconds).min() ?? 0
        #expect(earliest > 3.5, "played from \(earliest), log \(harness.lines.values)")
        position.cancel()
        await harness.stop()
    }
}

/// A fixture server and an engine with its films read ahead into a folder of its own.
@MainActor
private struct ScanHarness {
    let server: FixtureServer
    let base: URL
    let engine: DemuxEngine
    let folder = FileManager.default.temporaryDirectory.appending(path: "scan-\(UUID().uuidString)")
    let lines = ScanLogLines()

    init(sleep: @escaping @Sendable (Duration) async throws -> Void = { _ in }) async throws {
        server = try FixtureServer()
        base = try await server.start()
        let lines = self.lines
        engine = DemuxEngine(sleep: sleep, log: { lines.add($0) })
        engine.filmLimits.store = TimeshiftStore(root: folder)
        engine.filmLimits.keepFree = 0
    }

    func url(_ path: String) -> URL {
        base.appending(path: path)
    }

    func stop() async {
        await engine.stop()
        await server.stop()
        try? FileManager.default.removeItem(at: folder)
    }
}

/// The engine's log lines, for failure messages.
private final class ScanLogLines: @unchecked Sendable {
    private let lock = NSLock()
    private var all: [String] = []

    func add(_ line: String) {
        lock.withLock { all.append(line) }
    }

    var values: [String] { lock.withLock { all } }
}
