@preconcurrency import AVFoundation
import AntennaCore
import CoreMedia
import Foundation

extension DemuxEngine {
    // MARK: Play and pause

    public func play() async {
        switch state {
        case .paused where reopensOnPlay:
            await startAgain()
        case .ended:
            await startAgain(fromStart: true)
        case .paused:
            guard current?.start != nil else { return }
            wantsPlay = true
            synchronizer.rate = 1
            set(.playing)
        case .loading:
            guard current?.start != nil else { return }
            wantsPlay = true
            synchronizer.rate = 1
        case .buffering:
            // The clock starts again once enough is queued.
            wantsPlay = true
        case .idle, .playing, .reconnecting, .failed:
            return
        }
    }

    public func pause() async {
        switch state {
        case .loading, .reconnecting:
            // Stops the attempts; play starts the stream again.
            generation += 1
            wantsPlay = false
            release()
            reopensOnPlay = true
            set(.paused)
        case .playing, .buffering:
            wantsPlay = false
            synchronizer.rate = 0
            publishPosition()
            if !isTimeshifting, isLive || current?.start?.canSeek == false {
                // Live TV lets the provider's connections go; play opens
                // what is on air then. A film that cannot skip starts again.
                generation += 1
                openAhead([])
                release()
                reopensOnPlay = true
            }
            set(.paused)
        case .idle, .paused, .ended, .failed:
            return
        }
    }

    /// Opens the last address again and plays it, as after pausing live TV
    /// or a load or reconnect.
    func startAgain(fromStart: Bool = false) async {
        guard let request else { return }
        generation += 1
        let mine = generation
        reopensOnPlay = false
        wantsPlay = true
        resumeAfter = nil
        filmResume = nil
        budget = ReconnectBudget(refusalsAreFinal: refusalsAreFinal)
        set(.loading)
        do {
            var options = request.options
            if fromStart { options.startPosition = nil }
            try await openAtSavedTime(request.url, options: options, generation: mine)
        } catch let failure as PlaybackFailure {
            guard generation == mine else { return }
            close()
            set(.failed(failure))
        } catch {
            return
        }
    }
}
