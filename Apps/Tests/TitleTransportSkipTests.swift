import AntennaCore
import Foundation
import Testing

@testable import Antenna

/// Skips and scans that keep up with the presses: one move on its way at a
/// time, presses meanwhile adding up, and nothing asked of an engine that
/// cannot move yet. The owner had to wait about two seconds between skips.
@MainActor
@Suite struct TitleTransportSkipTests {
    let engine = ScriptedEngine()
    let clock = ManualClock()
    let gate = MoveGate()

    /// A transport whose moves wait at the gate before they reach the
    /// scripted engine. Scan steps land on the time `landing` gives.
    private func transport(landing: @escaping @MainActor (Duration) -> TitleTransport.Moved = { .landed($0) }) -> (
        TitleTransport, Task<Void, Never>
    ) {
        let engine = engine
        let gate = gate
        let transport = TitleTransport(
            .init(
                engine: engine,
                seek: { time in
                    await gate.pass(time)
                    do {
                        try await engine.seek(to: time)
                        return true
                    } catch {
                        return false
                    }
                },
                scanMove: { time in
                    await gate.pass(time)
                    try? await engine.seek(to: time)
                    return landing(time)
                }, hold: .milliseconds(80), now: { [clock] in clock.now }, scanTick: .milliseconds(10)))
        let follow = Task { await transport.follow() }
        return (transport, follow)
    }

    private func playing(at seconds: Int, _ transport: TitleTransport) async {
        try? await engine.load(URL(fileURLWithPath: "/film.mkv"), options: PlaybackOptions())
        await engine.play()
        engine.send(position: seconds)
        _ = await eventually { transport.position.time == .seconds(seconds) && transport.state == .playing }
    }

    @Test(
        "player-controls-and-playback-errors/move-around-in-a-movie-or-episode five quick skips land at plus 50 in two moves"
    )
    func quickSkipsAddUp() async {
        let (transport, follow) = transport()
        defer { follow.cancel() }
        await playing(at: 600, transport)
        var shown: [String] = []
        for _ in 0..<5 {
            transport.skip(forward: true)
            shown.append(transport.times.elapsed)
        }
        #expect(shown == ["10:10", "10:20", "10:30", "10:40", "10:50"], "no press is lost")
        #expect(await eventually { gate.waiting == [.seconds(610)] }, "one move on its way")
        gate.release()
        #expect(await eventually { gate.waiting == [.seconds(650)] }, "then one move to where the presses add up to")
        #expect(transport.times.elapsed == "10:50")
        gate.release()
        #expect(await eventually { engine.seeks == [.seconds(610), .seconds(650)] })
        #expect(await eventually { transport.pending == nil })
    }

    @Test(
        "player-controls-and-playback-errors/move-around-in-a-movie-or-episode a skip while loading waits, quietly"
    )
    func skipWhileLoading() async {
        gate.opens()
        let (transport, follow) = transport()
        defer { follow.cancel() }
        try? await engine.load(URL(fileURLWithPath: "/film.mkv"), options: PlaybackOptions())
        engine.send(position: 600)
        #expect(await eventually { transport.position.time == .seconds(600) && transport.state == .loading })
        transport.skip(forward: true)
        transport.skip(forward: true)
        #expect(transport.times.elapsed == "10:20")
        try? await Task.sleep(for: .milliseconds(50))
        #expect(engine.seeks.isEmpty, "nothing is asked while it loads")
        #expect(transport.notice == nil)
        await engine.play()
        #expect(await eventually { engine.seeks == [.seconds(620)] })
    }

    @Test(
        "player-controls-and-playback-errors/fast-forward-and-rewind-in-a-movie-or-episode a slow step: the bar shows its picture"
    )
    func slowStep() async {
        let (transport, follow) = transport(landing: { _ in .landed(.seconds(605)) })
        defer { follow.cancel() }
        await playing(at: 600, transport)
        transport.beginScan(forward: true)
        #expect(await eventually { engine.state == .paused })
        clock.advance(.seconds(5))
        #expect(await eventually { gate.waiting == [.seconds(610)] })
        clock.advance(.seconds(5))
        try? await Task.sleep(for: .milliseconds(50))
        #expect(gate.waiting == [.seconds(610)], "no second step while the first is on its way")
        #expect(transport.times.elapsed == "10:00", "the bar stays on the picture shown")
        gate.release()
        #expect(await eventually { transport.times.elapsed == "10:05" }, "the bar shows where the step landed")
        clock.advance(.milliseconds(500))
        #expect(await eventually { gate.waiting == [.seconds(621)] }, "the next step half a second after the landing")
        gate.opens()
        #expect(await eventually { engine.seeks.last == .seconds(621) })
        transport.playPause()
        #expect(!transport.isScanning)
        #expect(await eventually { engine.seeks.last == .seconds(605) && engine.state == .playing }, "play starts at the picture seen")
    }

    @Test(
        "player-controls-and-playback-errors/fast-forward-and-rewind-in-a-movie-or-episode a step that fails ends the scan under the error"
    )
    func failedStep() async {
        gate.opens()
        let (transport, follow) = transport(landing: { _ in .failed })
        defer { follow.cancel() }
        await playing(at: 600, transport)
        transport.beginScan(forward: true)
        clock.advance(.seconds(1))
        #expect(await eventually { !transport.isScanning })
        try? await Task.sleep(for: .milliseconds(50))
        #expect(transport.notice == nil, "the error says what went wrong, not that the stream cannot skip")
        #expect(engine.state == .paused, "it does not play on")
    }

    @Test(
        "player-controls-and-playback-errors/fast-forward-and-rewind-in-a-movie-or-episode a hold while loading does not scan"
    )
    func scanWhileLoading() async {
        gate.opens()
        let (transport, follow) = transport()
        defer { follow.cancel() }
        try? await engine.load(URL(fileURLWithPath: "/film.mkv"), options: PlaybackOptions())
        engine.send(position: 600)
        #expect(await eventually { transport.position.time == .seconds(600) && transport.state == .loading })
        transport.beginScan(forward: true)
        #expect(!transport.isScanning)
        try? await Task.sleep(for: .milliseconds(50))
        #expect(engine.state == .loading, "pausing a loading title would close its stream")
        #expect(transport.notice == nil)
    }

    /// On Apple TV a finger resting on the touch surface while paused set a
    /// target, and a hold of left or right then did nothing.
    @Test(
        "player-controls-and-playback-errors/fast-forward-and-rewind-in-a-movie-or-episode a hold during a touch drops its target"
    )
    func holdDuringATouch() async {
        gate.opens()
        let (transport, follow) = transport()
        defer { follow.cancel() }
        await playing(at: 600, transport)
        await engine.pause()
        #expect(await eventually { transport.isPaused })
        transport.beginSlide()
        transport.slide(by: 0.01)
        #expect(transport.isScrubbing)
        transport.beginScan(forward: true)
        #expect(transport.isScanning)
        #expect(!transport.isScrubbing)
        transport.slide(by: 0.3)
        transport.endSlide()
        #expect(!transport.isScrubbing, "the rest of the touch sets no target")
        clock.advance(.seconds(2))
        #expect(await eventually { engine.seeks.last == .seconds(604) })

        transport.cancelScan()
        #expect(await eventually { engine.seeks.last == .seconds(600) })
        transport.beginSlide()
        transport.slide(by: 0.1)
        transport.endSlide()
        transport.beginScan(forward: true)
        #expect(!transport.isScanning, "a target from a touch that ended stays")
        #expect(transport.isScrubbing)
    }
}

/// Holds each move until the test lets it through, and records the times asked.
@MainActor
final class MoveGate {
    private var held: [(time: Duration, go: CheckedContinuation<Void, Never>)] = []
    private var isOpen = false

    /// The times of the moves waiting, oldest first.
    var waiting: [Duration] { held.map(\.time) }

    func pass(_ time: Duration) async {
        guard !isOpen else { return }
        await withCheckedContinuation { held.append((time, $0)) }
    }

    /// Lets the moves waiting through.
    func release() {
        let going = held
        held = []
        for move in going { move.go.resume() }
    }

    /// Lets every move through from now on.
    func opens() {
        isOpen = true
        release()
    }
}
