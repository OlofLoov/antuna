import AntennaCore
import Foundation

extension ShelfPlayback {
    /// Moves the title on screen to `time` and saves it as the place to
    /// resume. A title that already ended opens again from `time` and
    /// plays. Returns false when its server cannot skip
    /// (player-controls-and-playback-errors/move-around-in-a-movie-or-episode).
    func seek(to time: Duration) async -> Bool {
        guard let playing, let request else { return false }
        if case .ended = await engine.state {
            var options = request.options
            options.startPosition = time
            do {
                try await engine.load(request.url, options: options)
            } catch {
                return true
            }
            guard self.playing == playing else { return true }
            await engine.play()
        } else {
            do {
                try await engine.seek(to: time)
            } catch is CancellationError {
                // A newer move or load took over; it says what it has to.
                return true
            } catch {
                return false
            }
        }
        moved(to: time, in: playing)
        return true
    }

    /// One step of fast-forward or rewind: moves to the whole picture at or
    /// before `time` and saves where it landed
    /// (player-controls-and-playback-errors/fast-forward-and-rewind-in-a-movie-or-episode).
    func scanMove(to time: Duration) async -> TitleTransport.Moved {
        guard let playing else { return .refused }
        let landed: Duration
        do {
            landed = try await engine.seekToKeyframe(near: time)
        } catch is SeekRefusal {
            return .refused
        } catch is CancellationError {
            return .replaced
        } catch {
            return .failed
        }
        guard self.playing == playing else { return .replaced }
        moved(to: landed, in: playing)
        return .landed(landed)
    }
}
