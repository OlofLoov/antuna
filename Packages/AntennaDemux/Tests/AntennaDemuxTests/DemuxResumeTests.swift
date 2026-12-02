import AntennaCore
import AntennaTestSupport
import CoreMedia
import Foundation
import Testing

@testable import AntennaDemux

/// `DemuxEngine` after a stall or a drop on live TV: a short stall plays on
/// from where it stopped, and a reconnect never shows a moment again that
/// was on screen before it. channel.ts is six seconds from 1.4 s on its own
/// clock with a keyframe every second; a new connection to it starts at
/// its beginning, as a provider that sends what it holds of the channel.
@MainActor
@Suite(.serialized, .timeLimit(.minutes(1))) struct DemuxResumeTests {
    /// A little faster than channel.ts plays.
    static let rate = 40_000

    @Test("playback-engine/a-dropped-channel-reconnects a provider that pauses two seconds plays on without a reconnect")
    func shortStallPlaysOn() async throws {
        let harness = try await ResumeHarness()
        await harness.server.script("/channel.ts", .pacedWithPause(bytesPerSecond: Self.rate, afterBytes: 60_000, pause: .seconds(2)))
        let states = Recorded(await harness.engine.states())
        try await harness.engine.load(harness.url("channel.ts"))
        await harness.engine.play()
        let watch = ShownWatch(harness.engine)
        #expect(await eventually(timeout: .seconds(8)) { states.values.drop { $0 != .buffering }.contains(.playing) })
        #expect(!states.values.contains { $0.isReconnecting })
        #expect(await harness.server.requests(for: "/channel.ts").count == 1)
        // In step again: what comes after the stall is queued ahead of the clock.
        #expect(await eventually(timeout: .seconds(2)) { harness.aheadOfClock > 0.2 })
        #expect(watch.wentBack == nil)
        watch.cancel()
        states.cancel()
        await harness.stop()
    }

    @Test("playback-engine/a-reconnect-never-goes-back a live channel at the edge resumes after the last frame shown")
    func reconnectAtLive() async throws {
        let harness = try await ResumeHarness()
        await harness.server.script("/channel.ts", .pacedCut(bytesPerSecond: Self.rate, afterBytes: 110_000))
        let states = Recorded(await harness.engine.states())
        try await harness.engine.load(harness.url("channel.ts"))
        await harness.engine.play()
        let watch = ShownWatch(harness.engine)
        #expect(await eventually(timeout: .seconds(15)) { states.values.contains { $0.isReconnecting } })
        let shown = try #require(harness.engine.resumeAfter)
        #expect(shown.seconds > 3)
        #expect(await eventually { harness.engine.state == .playing })
        let start = try #require(harness.engine.current?.start?.startTime)
        #expect(start > shown)
        #expect(await harness.server.requests(for: "/channel.ts").count == 2)
        #expect(watch.wentBack == nil)
        watch.cancel()
        states.cancel()
        await harness.stop()
    }

    @Test(
        "playback-engine/a-reconnect-never-goes-back only old pictures count as stopped, and the next attempt plays what comes"
    )
    func onlyOldPictures() async throws {
        let harness = try await ResumeHarness()
        let file = try Data(contentsOf: FixtureServer.fixtures().appending(path: "channel.ts"))
        await harness.server.script(
            "/channel.ts", .pacedCut(bytesPerSecond: Self.rate, afterBytes: 110_000),
            .body(file.prefix(40_000 / 188 * 188), contentType: "video/mp2t"))
        let states = Recorded(await harness.engine.states())
        try await harness.engine.load(harness.url("channel.ts"))
        await harness.engine.play()
        #expect(await eventually(timeout: .seconds(20)) { states.values.contains(.reconnecting(attempt: 2, of: 8)) })
        #expect(await eventually { harness.engine.state == .playing })
        #expect(await harness.server.requests(for: "/channel.ts").count == 3)
        // The third connection sends the channel from its start, and with
        // nothing new on the second one it plays from there.
        let start = try #require(harness.engine.current?.start?.startTime)
        #expect(start.seconds < 2)
        #expect(!states.values.contains { if case .failed = $0 { true } else { false } })
        states.cancel()
        await harness.stop()
    }

    @Test("playback-engine/a-reconnect-never-goes-back with the live buffer, a drop at live resumes after the last frame shown")
    func bufferedReconnectAtLive() async throws {
        let harness = try await ResumeHarness(timeshift: .standard(for: .mac))
        await harness.server.script("/channel.ts", .pacedCut(bytesPerSecond: Self.rate, afterBytes: 120_000))
        await harness.server.always("/channel.ts", .paced(bytesPerSecond: Self.rate))
        let states = Recorded(await harness.engine.states())
        try await harness.engine.load(harness.url("channel.ts"), options: harness.options)
        await harness.engine.play()
        let watch = ShownWatch(harness.engine)
        #expect(await eventually(timeout: .seconds(15)) { states.values.contains { $0.isReconnecting } })
        let shown = try #require(harness.engine.resumeAfter)
        #expect(
            await eventually { harness.engine.state == .playing },
            "shown \(shown.seconds), states \(states.values), log \(harness.lines.values)")
        let start = try #require(harness.engine.current?.start?.startTime)
        #expect(start > shown)
        #expect(watch.wentBack == nil)
        watch.cancel()
        states.cancel()
        await harness.stop()
    }

    /// The new connection sends two thirds as fast as the channel plays, so
    /// the run after the reconnect starts at the newest keyframe with
    /// nothing queued past it.
    @Test("playback-engine/a-dropped-channel-reconnects a reconnect onto a provider slower than the picture buffers, then plays")
    func slowReconnectBuffers() async throws {
        let harness = try await ResumeHarness(timeshift: .standard(for: .mac))
        await harness.server.script("/channel.ts", .pacedCut(bytesPerSecond: Self.rate, afterBytes: 120_000))
        await harness.server.always("/channel.ts", .paced(bytesPerSecond: 22_000))
        let states = Recorded(await harness.engine.states())
        try await harness.engine.load(harness.url("channel.ts"), options: harness.options)
        await harness.engine.play()
        #expect(await eventually(timeout: .seconds(15)) { states.values.contains { $0.isReconnecting } })
        let after = { states.values.drop { !$0.isReconnecting } }
        #expect(
            await eventually(timeout: .seconds(15)) { after().contains(.buffering) && after().contains(.playing) },
            "states \(states.values), log \(harness.lines.values)")
        states.cancel()
        await harness.stop()
    }

    @Test("playback-engine/a-reconnect-never-goes-back behind live in the buffer, a drop plays on from the buffer and never goes back")
    func bufferedDropBehindLive() async throws {
        var limits = TimeshiftLimits.standard(for: .mac)
        limits.liveEdgeTolerance = 1
        let harness = try await ResumeHarness(timeshift: limits)
        await harness.server.script("/channel.ts", .pacedCut(bytesPerSecond: Self.rate, afterBytes: 150_000))
        await harness.server.always("/channel.ts", .paced(bytesPerSecond: Self.rate))
        let states = Recorded(await harness.engine.states())
        let statuses = Recorded(await harness.engine.timeshift())
        try await harness.engine.load(harness.url("channel.ts"), options: harness.options)
        await harness.engine.play()
        #expect(await eventually(timeout: .seconds(15)) { (statuses.values.last?.window?.duration ?? 0) > 2.5 })
        let window = try #require(statuses.values.last?.window)
        try await harness.engine.seek(to: window.start)
        #expect(await eventually { harness.engine.state == .playing })
        let watch = ShownWatch(harness.engine)
        // The provider's connection closes and the recorder opens another.
        #expect(await eventually(timeout: .seconds(10)) { await harness.server.requests(for: "/channel.ts").count == 2 })
        #expect(await eventually(timeout: .seconds(10)) { statuses.values.last?.window?.gaps.isEmpty == false })
        try await Task.sleep(for: .seconds(2))
        #expect(!states.values.contains { $0.isReconnecting })
        #expect(watch.wentBack == nil)
        watch.cancel()
        statuses.cancel()
        states.cancel()
        await harness.stop()
    }
}

/// Samples the moment on screen, in the stream's own times, every 50 ms.
@MainActor
private final class ShownWatch {
    private var latest: CMTime?
    /// The first sample earlier than the one before it, by more than a frame.
    private(set) var wentBack: (from: Double, to: Double)?
    private var task: Task<Void, Never>?

    init(_ engine: DemuxEngine) {
        task = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                if let shown = engine.shownStreamTime(), engine.state == .playing || engine.state == .buffering {
                    self?.note(shown)
                }
                try? await Task.sleep(for: .milliseconds(50))
            }
        }
    }

    private func note(_ shown: CMTime) {
        if let latest, wentBack == nil, shown.seconds < latest.seconds - 0.05 { wentBack = (latest.seconds, shown.seconds) }
        if latest.map({ shown > $0 }) ?? true { latest = shown }
    }

    func cancel() {
        task?.cancel()
    }
}

@MainActor
private struct ResumeHarness {
    let server: FixtureServer
    let base: URL
    let engine: DemuxEngine
    let store: TimeshiftStore
    let options: PlaybackOptions
    let lines: LogLines

    init(timeshift limits: TimeshiftLimits? = nil) async throws {
        server = try FixtureServer()
        base = try await server.start()
        let lines = LogLines()
        self.lines = lines
        engine = DemuxEngine(sleep: { _ in try await Task.sleep(for: .milliseconds(10)) }, log: { lines.add($0) })
        let store = TimeshiftStore(root: FileManager.default.temporaryDirectory.appending(path: "timeshift-\(UUID().uuidString)"))
        self.store = store
        options = PlaybackOptions(timeshift: limits.map { TimeshiftRequest(store: store, limits: $0) })
    }

    func url(_ path: String) -> URL {
        base.appending(path: path)
    }

    /// Seconds queued past the clock.
    var aheadOfClock: Double {
        guard let feed = engine.current?.videoFeed, feed.lastEnqueued.isNumeric else { return 0 }
        return CMTimeSubtract(feed.lastEnqueued, engine.synchronizer.currentTime()).seconds
    }

    func stop() async {
        await engine.stop()
        await server.stop()
        try? FileManager.default.removeItem(at: store.root)
    }
}

/// The engine's log lines, each with the seconds since the harness began.
private final class LogLines: @unchecked Sendable {
    private let lock = NSLock()
    private let began = ContinuousClock.now
    private var all: [String] = []

    func add(_ line: String) {
        let gone = ContinuousClock.now - began
        let seconds = Double(gone.components.seconds) + Double(gone.components.attoseconds) / 1e18
        lock.withLock { all.append(String(format: "%.2f ", seconds) + line) }
    }

    var values: [String] { lock.withLock { all } }
}

extension PlaybackState {
    fileprivate var isReconnecting: Bool {
        if case .reconnecting = self { return true }
        return false
    }
}
