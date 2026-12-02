import AntennaCore
import CoreMedia
import Foundation

extension DemuxEngine {
    // MARK: Drops and reconnects

    /// The bytes ran out. What was queued plays out first; `tick` then ends
    /// the film or treats the live stream as dropped.
    func bytesEnded(_ failure: PlaybackFailure?, generation mine: Int) {
        guard generation == mine, current != nil else { return }
        current?.bytesEnded = .some(failure)
    }

    /// A stream that played lost its data: reconnect after the budget's
    /// wait, or fail with `failure` once the budget says so.
    func dropped(_ failure: PlaybackFailure) {
        guard hasPlayed, let request, let next = budget.dropped(failure, at: .now) else {
            close()
            set(.failed(failure))
            return
        }
        log("demux reconnect \(next.attempt)/\(budget.maxAttempts) \(redacted(request.url)) \(failure)")
        if let shown = shownStreamTime() { resumeAfter = isLive ? shown : nil }
        generation += 1
        let mine = generation
        release()
        set(.reconnecting(attempt: next.attempt, of: budget.maxAttempts))
        let sleep = self.sleep
        reconnect = Task { [weak self] in
            do {
                try await sleep(next.delay)
            } catch {
                return
            }
            await self?.reopen(generation: mine)
        }
    }

    func reopen(generation mine: Int) async {
        guard generation == mine, let request else { return }
        do {
            try await openAtSavedTime(request.url, options: request.options, resumeAfter: isLive ? resumeAfter : nil, generation: mine)
        } catch let failure as PlaybackFailure {
            guard generation == mine else { return }
            // A provider with nothing past the moment shown, as one that
            // starts a short loop over on each connection: the next attempt
            // plays what it sends.
            if current?.run.marks.sentOnlyShown == true { resumeAfter = nil }
            dropped(failure)
        } catch {
            return
        }
    }

    /// The moment on screen in the stream's own times: the clock, or the
    /// last picture queued when the clock ran past it. Nil before a start.
    func shownStreamTime() -> CMTime? {
        guard let current, current.start != nil else { return nil }
        let video = current.videoFeed.lastEnqueued
        let last = video.isValid ? video : current.audioFeed.lastEnqueued
        let clock = synchronizer.currentTime()
        guard last.isNumeric, clock.isNumeric else { return nil }
        return CMTimeSubtract(min(clock, last), current.run.marks.shift)
    }
}
