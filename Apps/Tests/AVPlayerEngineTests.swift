import AntennaCore
import AntennaDemux
import AntennaTestSupport
import Foundation
import Testing

@testable import Antenna

/// Apple's player engine against the in-test server.
@MainActor
@Suite(.serialized, .timeLimit(.minutes(2))) struct AVPlayerEngineRoutingTests {
    @Test("playback-engine/every-common-stream-type-plays HLS plays through Apple's player")
    func playsHLS() async throws {
        try await plays(path: "hls/index.m3u8")
    }

    @Test(
        "playback-engine/every-common-stream-type-plays films and radio play through Apple's player", .progressiveHTTP,
        arguments: ["film.mp4", "radio.mp3", "radio.aac"])
    func playsProgressive(path: String) async throws {
        try await plays(path: path)
    }

    private func plays(path: String) async throws {
        let harness = try await PlayerHarness()
        let states = Recorded(await harness.engine.states())
        try await harness.engine.load(harness.url(path))
        await harness.engine.play()
        #expect(await eventually { harness.engine.state == .playing })
        #expect(!states.values.contains { $0.isFailure })
        states.cancel()
        await harness.stop()
    }

    @Test("playback-engine/every-common-stream-type-plays a raw-looking address that serves HLS plays with no error")
    func hlsAtARawAddress() async throws {
        let harness = try await PlayerHarness()
        await harness.server.always("/live/u/p/42", .body(try harness.absolutePlaylist(), contentType: "application/octet-stream"))
        let routed = RoutedEngine(system: harness.engine, demuxer: harness.engine)
        try await routed.load(harness.url("live/u/p/42"))
        await routed.play()
        #expect(await eventually { harness.engine.state == .playing })
        await harness.stop()
    }

    @Test(
        "playback-engine/every-common-stream-type-plays an MP4 whose HEVC Apple's player cannot decode goes to the demuxer",
        .progressiveHTTP)
    func undecodableFileHandsOver() async throws {
        let harness = try await PlayerHarness()
        await #expect(throws: EngineHandoff.toDemuxer) { try await harness.engine.load(harness.url("hev1.mp4")) }
        #expect(harness.engine.state == .idle)
        await harness.stop()
    }

    @Test(
        "playback-engine/hevc-plays-wherever-the-device-decodes-it HEVC 4:2:2 and hev1 with in-band parameter sets go to the demuxer",
        .progressiveHTTP, arguments: ["hevc-422.mp4", "hev1-in-band.mp4"])
    func hevcApplesPlayerSkipsHandsOver(file: String) async throws {
        let harness = try await PlayerHarness()
        await #expect(throws: EngineHandoff.toDemuxer) { try await harness.engine.load(harness.url(file)) }
        #expect(harness.engine.state == .idle)
        await harness.stop()
    }

    @Test("playback-engine/hevc-plays-wherever-the-device-decodes-it a file with no decoder on Apple's player tries the demuxer")
    func decoderNotFoundHandsOver() {
        #expect(AVPlayerEngine.handsOver(.cannotDecode(codec: "hevc")))
        #expect(AVPlayerEngine.handsOver(.cannotDecode(codec: "dolby vision")))
        #expect(!AVPlayerEngine.handsOver(.notFound))
        #expect(!AVPlayerEngine.handsOver(.unreadable))
        #expect(AVPlayerEngine.handsOver(.cannotDecode(codec: "av1")) == DemuxEngine.decodesInHardware(codec: "av1"))
    }

    @Test("playback-engine/every-common-stream-type-plays raw MPEG-TS at an HLS address goes to the demuxer")
    func transportStreamAtHLSAddressHandsOver() async throws {
        let harness = try await PlayerHarness()
        let body = try Data(contentsOf: harness.server.root.appending(path: "channel.ts"))
        await harness.server.always("/live.m3u8", .body(body, contentType: "application/octet-stream"))
        await #expect(throws: EngineHandoff.toDemuxer) { try await harness.engine.load(harness.url("live.m3u8")) }
        #expect(harness.engine.state == .idle)
        await harness.stop()
    }
}

@MainActor
@Suite(.serialized, .timeLimit(.minutes(2))) struct AVPlayerEngineSwitchingTests {
    @Test("playback-engine/starting-a-channel-replaces-the-old-one-cleanly loading until playing, then idle after stop, nothing in between")
    func cleanTransitions() async throws {
        let harness = try await PlayerHarness()
        let states = Recorded(await harness.engine.states())
        try await harness.engine.load(harness.url("hls/index.m3u8"))
        await harness.engine.play()
        #expect(await eventually { harness.engine.state == .playing })
        try await harness.engine.load(harness.url("live/hls/index.m3u8"))
        await harness.engine.play()
        #expect(await eventually { harness.engine.state == .playing })
        await harness.engine.stop()
        #expect(await eventually { states.last == .idle })
        #expect(states.values == [.idle, .loading, .playing, .loading, .playing, .idle])
        states.cancel()
        await harness.stop()
    }

    @Test("playback-engine/starting-a-channel-replaces-the-old-one-cleanly the old connection closes before the new one opens")
    func oneConnectionAtATime() async throws {
        let harness = try await PlayerHarness()
        try await harness.engine.load(harness.url("live/hls/index.m3u8"))
        await harness.engine.play()
        #expect(await eventually { harness.engine.state == .playing })
        for index in 0..<3 { await harness.server.always("/live/hls/segment\(index).ts", .stall(afterBytes: 2000)) }
        #expect(await eventually { await harness.server.openPaths.contains { $0.hasPrefix("/live/") } })
        try await harness.engine.load(harness.url("hls/index.m3u8"))
        let first = try #require(await harness.server.requests(for: "/hls/index.m3u8").first)
        #expect(!first.openAtArrival.contains { $0.hasPrefix("/live/") })
        await harness.stop()
    }

    @Test("playback-engine/starting-a-channel-replaces-the-old-one-cleanly an abandoned load ends quietly")
    func abandonedLoadEndsQuietly() async throws {
        let harness = try await PlayerHarness()
        await harness.server.always("/channel.ts", .stall(afterBytes: 0))
        let states = Recorded(await harness.engine.states())
        let abandoned = Task { try await harness.engine.load(harness.url("channel.ts")) }
        #expect(await eventually { await !harness.server.requests(for: "/channel.ts").isEmpty })
        try await harness.engine.load(harness.url("hls/index.m3u8"))
        await #expect(throws: CancellationError.self) { try await abandoned.value }
        #expect(!states.values.contains { $0.isFailure })
        await harness.engine.stop()
        #expect(harness.engine.state == .idle)
        states.cancel()
        await harness.stop()
    }

    @Test("playback-engine/starting-a-channel-replaces-the-old-one-cleanly nothing from the previous channel is reported")
    func nothingLeftOver() async throws {
        let harness = try await PlayerHarness()
        try await harness.engine.load(harness.url("hls/index.m3u8"))
        await harness.engine.play()
        #expect(await eventually { harness.engine.state == .playing })
        let presentation = Recorded(await harness.engine.presentation())
        let position = Recorded(await harness.engine.position())
        let tracks = Recorded(await harness.engine.tracks())
        try await harness.engine.load(harness.url("live/hls/index.m3u8"))
        #expect(await eventually { presentation.last == .some(nil) && position.last == .zero && tracks.last == .empty })
        presentation.cancel()
        position.cancel()
        tracks.cancel()
        await harness.stop()
    }
}

@MainActor
@Suite(.serialized, .timeLimit(.minutes(2))) struct AVPlayerEngineRetryTests {
    @Test("playback-engine/a-channel-that-won-t-start-is-retried-briefly a busy server is tried again while loading shows")
    func busyServerRetried() async throws {
        let harness = try await PlayerHarness()
        await harness.server.script("/hls/index.m3u8", .status(503), .status(500))
        let states = Recorded(await harness.engine.states())
        try await harness.engine.load(harness.url("hls/index.m3u8"))
        #expect(states.values == [.idle, .loading])
        #expect(await harness.server.requests(for: "/hls/index.m3u8").count >= 3)
        states.cancel()
        await harness.stop()
    }

    @Test("playback-engine/a-channel-that-won-t-start-is-retried-briefly a refused login fails at once")
    func refusedLoginNotRetried() async throws {
        let harness = try await PlayerHarness()
        await harness.server.always("/hls/index.m3u8", .status(401))
        await #expect(throws: PlaybackFailure.notAllowed) { try await harness.engine.load(harness.url("hls/index.m3u8")) }
        #expect(await harness.server.requests(for: "/hls/index.m3u8").count == 1)
        #expect(harness.engine.state == .failed(.notAllowed))
        await harness.stop()
    }

    @Test("playback-engine/a-dropped-channel-reconnects a live channel that drops reconnects with numbered attempts")
    func dropReconnects() async throws {
        let harness = try await PlayerHarness(fastWaits: true)
        let states = Recorded(await harness.engine.states())
        try await harness.engine.load(harness.url("live/hls/index.m3u8"))
        await harness.engine.play()
        #expect(await eventually { harness.engine.state == .playing })
        await harness.server.always("/live/hls/index.m3u8", .status(503))
        for index in 0..<3 { await harness.server.always("/live/hls/segment\(index).ts", .status(503)) }
        #expect(await eventually(timeout: .seconds(40)) { states.values.contains(.reconnecting(attempt: 1, of: 8)) })
        await harness.server.serveEverything()
        #expect(await eventually(timeout: .seconds(30)) { harness.engine.state == .playing })
        states.cancel()
        await harness.stop()
    }

    /// A reconnect whose segments never come moves on to the next attempt.
    /// HLS on the simulator fails such an item on the ready timeout; an
    /// item that turns ready and never plays is caught by the stall watch.
    @Test("playback-engine/a-dropped-channel-reconnects a reconnect that opens but never plays tries again")
    func reconnectThatNeverPlays() async throws {
        let harness = try await PlayerHarness(fastWaits: true)
        let states = Recorded(await harness.engine.states())
        try await harness.engine.load(harness.url("live/hls/index.m3u8"))
        await harness.engine.play()
        #expect(await eventually { harness.engine.state == .playing })
        for index in 0..<3 { await harness.server.always("/live/hls/segment\(index).ts", .stall(afterBytes: 0)) }
        harness.engine.dropped(.stoppedSendingData)
        #expect(await eventually(timeout: .seconds(60)) { states.values.contains(.reconnecting(attempt: 2, of: 8)) })
        states.cancel()
        await harness.stop()
    }

    @Test("playback-engine/a-dropped-channel-reconnects when attempts run out it fails with the last reason")
    func attemptsRunOut() async throws {
        let harness = try await PlayerHarness(fastWaits: true)
        try await harness.engine.load(harness.url("live/hls/index.m3u8"))
        await harness.engine.play()
        #expect(await eventually { harness.engine.state == .playing })
        await harness.server.always("/live/hls/index.m3u8", .status(503))
        for index in 0..<3 { await harness.server.always("/live/hls/segment\(index).ts", .status(503)) }
        #expect(await eventually(timeout: .seconds(60)) { harness.engine.state == .failed(.serverError) })
        await harness.stop()
    }
}
