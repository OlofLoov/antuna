import AntennaCore
import AntennaTestSupport
import Foundation
import Testing

@testable import AntennaDemux

/// Films on the FFmpeg path: a saved time, skipping and the end, over a
/// server that takes byte ranges, and refusals where it cannot skip.
@MainActor
@Suite(.serialized, .timeLimit(.minutes(1))) struct DemuxFilmTests {
    @Test("playback-engine/films-start-where-you-left-off-skip-and-end a film opens at its saved time")
    func opensAtSavedTime() async throws {
        let harness = try await FilmHarness()
        let position = Recorded(await harness.engine.position())
        try await harness.engine.load(harness.url("channel.mkv"), options: PlaybackOptions(startPosition: .seconds(3)))
        await harness.engine.play()
        #expect(await eventually { harness.engine.state == .playing })
        #expect(await eventually { position.values.contains { $0.duration != nil } })
        // The film's first position, not a later one: counted from the
        // landing it would read zero.
        let first = position.values.first { $0.duration != nil }?.time.inSeconds ?? 0
        #expect(abs(first - 3) < 1.2)
        position.cancel()
        await harness.stop()
    }

    @Test("playback-engine/films-start-where-you-left-off-skip-and-end a saved time past the end starts at the beginning")
    func savedTimePastTheEnd() async throws {
        let harness = try await FilmHarness()
        let position = Recorded(await harness.engine.position())
        try await harness.engine.load(harness.url("channel.mkv"), options: PlaybackOptions(startPosition: .seconds(60)))
        await harness.engine.play()
        #expect(await eventually { harness.engine.state == .playing })
        #expect(await eventually { position.values.last.map { $0.duration != nil } == true })
        #expect((position.values.last?.time ?? .seconds(99)) < .seconds(1.5))
        position.cancel()
        await harness.stop()
    }

    @Test("playback-engine/films-start-where-you-left-off-skip-and-end a skip lands within a second, past the end it finishes")
    func skipAndFinish() async throws {
        let harness = try await FilmHarness()
        let position = Recorded(await harness.engine.position())
        try await harness.engine.load(harness.url("channel.mkv"))
        await harness.engine.play()
        #expect(await eventually { harness.engine.state == .playing })
        try await expectSkipLands(harness, position)
        try await harness.engine.seek(to: .seconds(30))
        #expect(harness.engine.state == .ended)
        let asked = await harness.server.requests(for: "/channel.mkv").count
        try await Task.sleep(for: .milliseconds(400))
        #expect(await harness.server.requests(for: "/channel.mkv").count == asked)
        await harness.engine.play()
        #expect(await eventually { harness.engine.state == .playing })
        #expect((position.values.last?.time ?? .seconds(99)) < .seconds(1.5))
        position.cancel()
        await harness.stop()
    }

    @Test("playback-engine/films-start-where-you-left-off-skip-and-end a skip forward and back each play on, with the clock running")
    func skipForwardAndBack() async throws {
        let harness = try await FilmHarness()
        let states = Recorded(await harness.engine.states())
        try await harness.engine.load(harness.url("channel.mkv"))
        await harness.engine.play()
        #expect(await eventually { harness.engine.state == .playing })
        for target in [Duration.seconds(4), .seconds(1)] {
            try await harness.engine.seek(to: target)
            // Buffering for a skip is not a stall: it plays once the first frame shows.
            #expect(await eventually(timeout: .seconds(5)) { harness.engine.state == .playing }, "skip to \(target)")
            let clock = harness.engine.synchronizer.currentTime()
            #expect(await eventually(timeout: .seconds(2)) { harness.engine.synchronizer.currentTime() > clock })
        }
        #expect(!states.values.contains { if case .reconnecting = $0 { true } else { false } })
        #expect(harness.engine.resumeAfter == nil)
        states.cancel()
        await harness.stop()
    }

    /// IPTV episodes often have keyframes 10 seconds or more apart. A skip
    /// of 10 seconds that landed on the keyframe before its target showed
    /// the last seconds again, and repeated skips never got further.
    @Test(
        "playback-engine/films-start-where-you-left-off-skip-and-end a skip between keyframes far apart lands on the asked time"
    )
    func skipBetweenSparseKeyframes() async throws {
        let harness = try await FilmHarness()
        let position = Recorded(await harness.engine.position())
        try await harness.engine.load(harness.url("sparse-keyframes.mkv"))
        await harness.engine.play()
        #expect(await eventually { harness.engine.state == .playing })
        // Keyframes at 0, 10 and 20 seconds: every target lies past the keyframe the skip opens at.
        // The film ends at 24 seconds, and a skip made after the end does not play on.
        // The skip near the end comes last and leaves three seconds of play.
        for target in [3.0, 13.0, 8.0, 21.0] {
            let before = position.values.count
            try await harness.engine.seek(to: .seconds(target))
            let after = { position.values.dropFirst(before).filter { $0.duration != nil } }
            #expect(await eventually(timeout: .seconds(20)) { harness.engine.state == .playing }, "skip to \(target)")
            #expect(await eventually { after().count >= 3 })
            let landed = after().first?.time.inSeconds ?? 0
            #expect(abs(landed - target) < 0.1, "skip to \(target) landed at \(landed), log \(harness.lines.values)")
            let earliest = after().map(\.time.inSeconds).min() ?? 0
            #expect(earliest > target - 0.1, "skip to \(target) went back to \(earliest)")
        }
        position.cancel()
        await harness.stop()
    }

    /// The film reports 24.021 s, but its last picture and sound end at
    /// 24.000 s. A skip to 24.010 s hid every picture and dropped every
    /// sound after the seek, so nothing started and it failed as unreadable.
    @Test("playback-engine/films-start-where-you-left-off-skip-and-end a skip past the last picture finishes the film")
    func skipPastTheLastPicture() async throws {
        let harness = try await FilmHarness()
        let position = Recorded(await harness.engine.position())
        try await harness.engine.load(harness.url("sparse-keyframes.mkv"))
        await harness.engine.play()
        #expect(await eventually { harness.engine.state == .playing })
        try await harness.engine.seek(to: .milliseconds(24010))
        #expect(harness.engine.state == .ended, "log \(harness.lines.values)")
        await harness.engine.play()
        #expect(await eventually { harness.engine.state == .playing })
        #expect((position.values.last?.time ?? .seconds(99)) < .seconds(1.5))
        position.cancel()
        await harness.stop()
    }

    @Test(
        "playback-engine/films-start-where-you-left-off-skip-and-end a saved time past the last picture starts at the beginning"
    )
    func savedTimePastTheLastPicture() async throws {
        let harness = try await FilmHarness()
        let position = Recorded(await harness.engine.position())
        let options = PlaybackOptions(startPosition: .milliseconds(24010))
        try await harness.engine.load(harness.url("sparse-keyframes.mkv"), options: options)
        await harness.engine.play()
        #expect(await eventually { harness.engine.state == .playing }, "log \(harness.lines.values)")
        #expect(await eventually { position.values.last.map { $0.duration != nil } == true })
        #expect((position.values.last?.time ?? .seconds(99)) < .seconds(1.5))
        position.cancel()
        await harness.stop()
    }

    /// Skips to 4s and expects the first position after it near 4s: the
    /// keyframe at or before it, counted from the film's start.
    private func expectSkipLands(_ harness: FilmHarness, _ position: Recorded<PlaybackPosition>) async throws {
        let before = position.values.count
        try await harness.engine.seek(to: .seconds(4))
        // A slow runner can take seconds to answer the range requests a skip makes.
        let film = { position.values.dropFirst(before).first { $0.duration != nil } }
        #expect(await eventually(timeout: .seconds(20)) { film() != nil })
        let landed = film()?.time.inSeconds ?? 0
        #expect(
            abs(landed - 4) < 1.2,
            "landed \(landed), state \(harness.engine.state), log \(harness.lines.values)")
    }

    @Test("playback-engine/films-start-where-you-left-off-skip-and-end a film with no index still lands where asked")
    func skipWithoutIndex() async throws {
        let harness = try await FilmHarness()
        let position = Recorded(await harness.engine.position())
        try await harness.engine.load(harness.url("film-no-index.mkv"))
        await harness.engine.play()
        #expect(await eventually { harness.engine.state == .playing })
        try await expectSkipLands(harness, position)
        position.cancel()
        await harness.stop()
    }

    /// MPEG-TS gives no length in its header; the engine measures it from
    /// the file's two ends, so a .ts movie resumes and skips too.
    @Test("playback-engine/films-start-where-you-left-off-skip-and-end an MPEG-TS film resumes and skips like any other")
    func skipInTransportStream() async throws {
        let harness = try await FilmHarness()
        let position = Recorded(await harness.engine.position())
        try await harness.engine.load(harness.url("channel.ts"), options: PlaybackOptions(startPosition: .seconds(2), isLive: false))
        await harness.engine.play()
        #expect(await eventually { harness.engine.state == .playing })
        #expect(await eventually { position.values.contains { $0.duration != nil } })
        let first = position.values.first { $0.duration != nil }
        #expect(abs((first?.time.inSeconds ?? 0) - 2) < 1.2)
        #expect(abs((first?.duration?.inSeconds ?? 0) - 6) < 0.5)
        try await expectSkipLands(harness, position)
        position.cancel()
        await harness.stop()
    }

    /// Many providers answer a range with 206 but never send
    /// Accept-Ranges, and send a film with no length unless asked for a range.
    @Test("playback-engine/films-start-where-you-left-off-skip-and-end a server that skips without saying so skips")
    func skipsOnQuietServer() async throws {
        let harness = try await FilmHarness()
        await harness.server.always("/channel.mkv", .quietRanges)
        let position = Recorded(await harness.engine.position())
        try await harness.engine.load(harness.url("channel.mkv"), options: PlaybackOptions(isLive: false))
        await harness.engine.play()
        #expect(await eventually { harness.engine.state == .playing })
        #expect(await eventually { position.values.contains { $0.duration != nil } })
        #expect(position.values.last?.canSkip == true)
        try await expectSkipLands(harness, position)
        position.cancel()
        await harness.stop()
    }

    @Test("playback-engine/films-start-where-you-left-off-skip-and-end a film behind a redirect skips")
    func skipsBehindRedirect() async throws {
        let harness = try await FilmHarness()
        await harness.server.always("/movie/1.mkv", .redirect(to: "/channel.mkv"))
        let position = Recorded(await harness.engine.position())
        try await harness.engine.load(harness.url("movie/1.mkv"), options: PlaybackOptions(isLive: false))
        await harness.engine.play()
        #expect(await eventually { harness.engine.state == .playing })
        try await expectSkipLands(harness, position)
        position.cancel()
        await harness.stop()
    }

    @Test("playback-engine/films-start-where-you-left-off-skip-and-end a second skip while the first reopens the film still skips")
    func skipWhileSkipping() async throws {
        let harness = try await FilmHarness()
        // Played from its connection: with the film read ahead a skip asks the server for nothing.
        harness.engine.filmLimits.keepFree = .max / 2
        let position = Recorded(await harness.engine.position())
        try await harness.engine.load(harness.url("channel.mkv"), options: PlaybackOptions(isLive: false))
        await harness.engine.play()
        #expect(await eventually { harness.engine.state == .playing })
        let asked = await harness.server.requests(for: "/channel.mkv").count
        await harness.server.script("/channel.mkv", .stall(afterBytes: 0))
        let first = Task { try await harness.engine.seek(to: .seconds(2)) }
        #expect(await eventually { harness.engine.current?.start == nil })
        // The first skip clears the start before it asks the server; the
        // second skip waits until the stalled request is out, or it takes the stall.
        #expect(await eventually { await harness.server.requests(for: "/channel.mkv").count > asked })
        try await expectSkipLands(harness, position)
        first.cancel()
        position.cancel()
        await harness.stop()
    }

    @Test("playback-engine/films-start-where-you-left-off-skip-and-end a film whose server cannot skip refuses, live TV too")
    func refusesWithoutRanges() async throws {
        let harness = try await FilmHarness()
        await harness.server.always("/channel.mkv", .ignoreRanges)
        let position = Recorded(await harness.engine.position())
        try await harness.engine.load(harness.url("channel.mkv"), options: PlaybackOptions(startPosition: .seconds(3), isLive: false))
        #expect(await eventually { position.values.contains { $0.duration != nil } })
        #expect(position.values.last?.canSkip == false, "the controls know before a press")
        position.cancel()
        await #expect(throws: SeekRefusal.notSeekable) { try await harness.engine.seek(to: .seconds(2)) }
        try await harness.engine.load(harness.url("channel.ts"))
        await #expect(throws: SeekRefusal.live) { try await harness.engine.seek(to: .seconds(2)) }
        await harness.stop()
    }
}

/// A fixture server and an engine with no retry waits.
@MainActor
private struct FilmHarness {
    let server: FixtureServer
    let base: URL
    let engine: DemuxEngine

    init() async throws {
        server = try FixtureServer()
        base = try await server.start()
        let lines = LogLines()
        self.lines = lines
        engine = DemuxEngine(sleep: { _ in }, log: { lines.add($0) })
    }

    let lines: LogLines

    func url(_ path: String) -> URL {
        base.appending(path: path)
    }

    func stop() async {
        await engine.stop()
        await server.stop()
    }
}

/// The engine's log lines, for failure messages.
private final class LogLines: @unchecked Sendable {
    private let lock = NSLock()
    private var all: [String] = []

    func add(_ line: String) {
        lock.withLock { all.append(line) }
    }

    var values: [String] { lock.withLock { all } }
}
