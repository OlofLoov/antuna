import AntennaCore
import AntennaTestSupport
import Foundation
import Testing

@testable import AntennaDemux

/// A film or episode on the FFmpeg path whose connection drops while it
/// plays: the reconnect picks the film up where it was.
@MainActor
@Suite(.serialized, .timeLimit(.minutes(1))) struct DemuxFilmDropTests {
    /// A reconnect reopened the film at the time it was first opened at,
    /// so an episode that dropped minutes in went back to its start.
    @Test("playback-engine/a-dropped-channel-reconnects a film that drops resumes at the time it dropped, not where it opened")
    func filmResumesWhereItDropped() async throws {
        let harness = try await FilmDropHarness()
        let position = Recorded(await harness.engine.position())
        let states = Recorded(await harness.engine.states())
        try await harness.engine.load(harness.url("channel.mkv"), options: PlaybackOptions(startPosition: .seconds(1)))
        await harness.engine.play()
        #expect(await eventually(timeout: .seconds(10)) { (position.values.last?.time.inSeconds ?? 0) > 3 })
        let shown = position.values.last?.time.inSeconds ?? 0
        let before = position.values.count
        harness.engine.dropped(.stoppedSendingData)
        #expect(await eventually { states.values.contains { $0.isReconnecting } })
        #expect(await eventually(timeout: .seconds(10)) { harness.engine.state == .playing }, "log \(harness.lines.values)")
        let after = { position.values.dropFirst(before).filter { $0.duration != nil } }
        #expect(await eventually { !after().isEmpty })
        let landed = after().first?.time.inSeconds ?? 0
        #expect(abs(landed - shown) < 1, "dropped at \(shown), resumed at \(landed), log \(harness.lines.values)")
        position.cancel()
        states.cancel()
        await harness.stop()
    }
}

/// A fixture server and an engine with no retry waits.
@MainActor
private struct FilmDropHarness {
    let server: FixtureServer
    let base: URL
    let engine: DemuxEngine
    let lines = DropLogLines()

    init() async throws {
        server = try FixtureServer()
        base = try await server.start()
        let lines = self.lines
        engine = DemuxEngine(sleep: { _ in }, log: { lines.add($0) })
    }

    func url(_ path: String) -> URL {
        base.appending(path: path)
    }

    func stop() async {
        await engine.stop()
        await server.stop()
    }
}

/// The engine's log lines, for failure messages.
private final class DropLogLines: @unchecked Sendable {
    private let lock = NSLock()
    private var all: [String] = []

    func add(_ line: String) {
        lock.withLock { all.append(line) }
    }

    var values: [String] { lock.withLock { all } }
}

extension PlaybackState {
    fileprivate var isReconnecting: Bool {
        if case .reconnecting = self { return true }
        return false
    }
}
