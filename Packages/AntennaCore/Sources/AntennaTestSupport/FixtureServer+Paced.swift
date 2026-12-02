import Foundation
import Network

extension FixtureServer.Behavior {
    /// True for the behaviors that answer as a live channel, with no
    /// length and no byte ranges.
    var isLiveChannel: Bool {
        switch self {
        case .pacedWithPause, .pacedCut: true
        default: false
        }
    }
}

extension FixtureServer {
    /// Sends `file` as a live channel by `behavior`: 200 with no length and
    /// no `Accept-Ranges`, paced, ending as the behavior says.
    func sendLiveChannel(_ file: Data, type: String, behavior: Behavior, on connection: NWConnection) async throws {
        let header = head(status: 200, type: type, length: nil)
        switch behavior {
        case .pacedWithPause(let rate, let after, let pause):
            try await sendPaced(file, rate: rate, pause: (after, pause), head: header, on: connection)
        case .pacedCut(let rate, let bytes):
            try await sendPaced(file, rate: rate, cut: bytes, head: header, on: connection)
        default:
            connection.cancel()
        }
    }

    /// Sends `body` at `rate` bytes a second, holding back for `pause` once
    /// its bytes are out, then keeps the connection open, or closes it once
    /// `cut` bytes are out. Each step waits for the time its bytes are due
    /// since the first one, so a slow machine that oversleeps catches up
    /// instead of sending slower than `rate`.
    func sendPaced(
        _ body: Data, rate: Int, pause: (afterBytes: Int, length: Duration)? = nil, cut: Int? = nil, head: String,
        on connection: NWConnection
    ) async throws {
        try await Self.send(connection, head: head, body: Data())
        let step = max(188, rate / 10)
        let length = min(body.count, cut ?? body.count)
        var offset = 0
        var paused = pause == nil
        var due = ContinuousClock.now
        while offset < length {
            let end = min(length, offset + step)
            try await Self.send(connection, head: "", body: body.subdata(in: offset..<end))
            due += .seconds(Double(end - offset) / Double(rate))
            offset = end
            if !paused, let pause, offset >= pause.afterBytes {
                paused = true
                try await Task.sleep(for: pause.length)
                due = max(due, ContinuousClock.now)
            }
            try await Task.sleep(until: due, clock: .continuous)
        }
        if cut == nil {
            // Keep reading so a client that hangs up is seen as closed.
            while try await Self.receive(connection) != nil {}
        }
        connection.cancel()
    }
}
