import AntennaCore
import Foundation
import Testing

@testable import Antenna

/// Fast-forward and rewind in the movie and episode transport, over a
/// scripted engine and a clock the test moves.
@MainActor
@Suite struct TitleTransportScanTests {
    let engine = ScriptedEngine()
    let clock = ManualClock()
    let inputs = Counter()

    /// A transport whose seeks land on the scripted engine, on the manual
    /// clock, with a short hold and a fast tick.
    private func transport() -> (TitleTransport, Task<Void, Never>) {
        let engine = engine
        let clock = clock
        let inputs = inputs
        let transport = TitleTransport(
            .init(
                engine: engine,
                seek: { time in
                    do {
                        try await engine.seek(to: time)
                        return true
                    } catch {
                        return false
                    }
                }, hold: .milliseconds(80), input: { inputs.value += 1 }, now: { clock.now }, scanTick: .milliseconds(10)))
        let follow = Task { await transport.follow() }
        return (transport, follow)
    }

    private func playing(at seconds: Int, canSkip: Bool = true, _ transport: TitleTransport) async {
        try? await engine.load(URL(fileURLWithPath: "/film.mp4"), options: PlaybackOptions())
        await engine.play()
        engine.send(position: seconds, canSkip: canSkip)
        _ = await eventually { transport.position.time == .seconds(seconds) && transport.state == .playing }
    }

    @Test(
        "player-controls-and-playback-errors/fast-forward-and-rewind-in-a-movie-or-episode a hold scans at 2x, clicks step it, play goes on"
    )
    func scanAndPlay() async {
        let (transport, follow) = transport()
        defer { follow.cancel() }
        await playing(at: 600, transport)
        transport.beginScan(forward: true)
        #expect(transport.isScanning)
        #expect(
            transport.shownScan(Locale(identifier: "en_US"))
                == Transport.Scan(forward: true, badge: "2×", spoken: "Fast-forwarding at 2 times speed"))
        #expect(await eventually { engine.state == .paused }, "no sound while it scans")

        clock.advance(.seconds(5))
        #expect(await eventually { engine.seeks.last == .seconds(610) }, "the picture follows at twice real time")
        #expect(await eventually { transport.times.elapsed == "10:10" }, "the bar shows the picture")

        transport.skip(forward: true)
        #expect(transport.scan?.speed == 3, "a click while scanning steps the speed")
        clock.advance(.seconds(2))
        #expect(await eventually { engine.seeks.last == .seconds(616) })
        #expect(await eventually { transport.times.elapsed == "10:16" })

        transport.playPause()
        #expect(!transport.isScanning)
        #expect(await eventually { engine.state == .playing && engine.seeks.last == .seconds(616) })
    }

    @Test("player-controls-and-playback-errors/fast-forward-and-rewind-in-a-movie-or-episode Menu goes back to where the scan began")
    func cancel() async {
        let (transport, follow) = transport()
        defer { follow.cancel() }
        await playing(at: 724, transport)
        transport.beginScan(forward: false)
        clock.advance(.seconds(30))
        #expect(await eventually { engine.seeks.last == .seconds(664) })
        transport.cancelScan()
        #expect(!transport.isScanning)
        #expect(await eventually { engine.seeks.last == .seconds(724) && engine.state == .playing }, "it plays, as it did")
    }

    @Test("player-controls-and-playback-errors/fast-forward-and-rewind-in-a-movie-or-episode a scan from pause goes back paused")
    func fromPause() async {
        let (transport, follow) = transport()
        defer { follow.cancel() }
        await playing(at: 600, transport)
        await engine.pause()
        #expect(await eventually { transport.isPaused })
        transport.beginScan(forward: true)
        clock.advance(.seconds(3))
        #expect(await eventually { engine.seeks.last == .seconds(606) })
        transport.cancelScan()
        #expect(await eventually { engine.seeks.last == .seconds(600) })
        try? await Task.sleep(for: .milliseconds(50))
        #expect(engine.state == .paused)
    }

    @Test(
        "player-controls-and-playback-errors/fast-forward-and-rewind-in-a-movie-or-episode the end finishes the title, the start plays it")
    func ends() async {
        let (transport, follow) = transport()
        defer { follow.cancel() }
        await playing(at: 5390, transport)
        transport.beginScan(forward: true)
        clock.advance(.seconds(6))
        #expect(await eventually { !transport.isScanning })
        #expect(await eventually { engine.seeks.last == .seconds(5400) }, "a move to the end, as a skip past it")
        try? await Task.sleep(for: .milliseconds(50))
        #expect(engine.state == .paused, "no play after the end, which would start the film again")

        await playing(at: 8, transport)
        transport.beginScan(forward: false)
        clock.advance(.seconds(5))
        #expect(await eventually { !transport.isScanning })
        #expect(await eventually { engine.seeks.last == .zero && engine.state == .playing }, "it plays from the beginning")
    }

    @Test("player-controls-and-playback-errors/fast-forward-and-rewind-in-a-movie-or-episode a server that cannot skip refuses a scan")
    func cannotSkip() async {
        let (transport, follow) = transport()
        defer { follow.cancel() }
        await playing(at: 600, canSkip: false, transport)
        transport.beginScan(forward: true)
        #expect(!transport.isScanning)
        #expect(transport.notice == TitleTransport.cannotSkip)
        try? await Task.sleep(for: .milliseconds(50))
        #expect(engine.state == .playing)
        #expect(engine.seeks.isEmpty)
    }

    @Test("player-controls-and-playback-errors/fast-forward-and-rewind-in-a-movie-or-episode a refused move ends the scan and plays on")
    func refusedMove() async {
        let (transport, follow) = transport()
        defer { follow.cancel() }
        await playing(at: 600, transport)
        engine.refusesSeeks = true
        transport.beginScan(forward: true)
        clock.advance(.seconds(1))
        #expect(await eventually { !transport.isScanning })
        #expect(await eventually { transport.notice == TitleTransport.cannotSkip && engine.state == .playing })
    }

    @Test(
        "player-controls-and-playback-errors/fast-forward-and-rewind-in-a-movie-or-episode controls stay, input counts, a drag ends it"
    )
    func controlsInputAndDrag() async {
        let (transport, follow) = transport()
        defer { follow.cancel() }
        await playing(at: 600, transport)
        let before = inputs.value
        transport.beginScan(forward: true)
        transport.skip(forward: true)
        #expect(inputs.value == before + 2, "starting and stepping a scan are input for Still watching")
        try? await Task.sleep(for: .milliseconds(300))
        #expect(transport.controlsShown, "the controls stay while it scans")

        transport.drag(to: 0.5)
        #expect(!transport.isScanning)
        transport.endDrag()
        #expect(await eventually { engine.seeks.last == .seconds(2700) && engine.state == .playing }, "it plays from the release")
    }
}
