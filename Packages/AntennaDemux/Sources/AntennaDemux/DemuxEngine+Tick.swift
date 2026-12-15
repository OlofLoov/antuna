@preconcurrency import AVFoundation
import AntennaCore
import CoreMedia
import Foundation

extension DemuxEngine {
    /// Marks playing once the first frame's time is reached, reports the
    /// position, waits out a short stall as buffering, and handles the end:
    /// a film ends once its last frame has played, and a live stream whose
    /// data stopped counts as dropped.
    ///
    /// A stall while playing stops the clock at the last frame queued and
    /// starts it again from there once `resumeAhead` is queued, so what
    /// comes after it plays on time instead of late
    /// (playback-engine/a-dropped-channel-reconnects). Buffering while a
    /// film's skip opens a new run is not a stall and plays once its first
    /// frame is on screen.
    func tick() {
        publishTimeshift()
        guard current?.start != nil else { return }
        checkSound()
        checkPicture()
        guard var current, let start = current.start else { return }
        watchClock(synchronizer.currentTime())
        let now = synchronizer.currentTime()
        publishCues(at: now)
        let last = current.videoFeed.lastEnqueued.isValid ? current.videoFeed.lastEnqueued : current.audioFeed.lastEnqueued
        let starved = last.isValid && now >= last
        switch state {
        case .loading, .reconnecting,
            .buffering where current.starvedSince == nil:
            // A run that starts, after a load, a reconnect or a film's skip,
            // runs its clock from its first frame. The clock moved past that
            // frame: it is on screen and time runs, which a stalled audio
            // output would not let happen. A clock that stays past the last
            // frame queued, as when a reconnect starts at the newest
            // keyframe of a provider that sends slower than the picture
            // plays, is a stall from the first frame: the run waits as one
            // instead of staying in loading or reconnecting while the
            // clock runs ahead of the pictures.
            guard wantsPlay, synchronizer.rate > 0, now > start.startTime else { break }
            if starved {
                guard let clockSet = current.clockSet, ContinuousClock.now - clockSet >= Self.clockSettles else { break }
                // A reconnect that shows its first frame and starves has not
                // played, so the minute since the drop keeps running
                // (playback-engine/a-dropped-channel-reconnects).
                hasPlayed = true
                if current.bytesEnded != nil, streamEnded(current) { return }
                current.starvedSince = .now
                self.current = current
                synchronizer.setRate(0, time: last)
                set(.buffering)
            } else {
                current.starvedSince = nil
                self.current = current
                hasPlayed = true
                budget.playing(at: .now)
                set(.playing)
            }
        case .buffering:
            // A stall: the clock stands at the last frame queued.
            if starved, streamEnded(current) { return }
            let ahead = last.isValid ? CMTimeSubtract(last, now) : .zero
            if wantsPlay, ahead > .zero, current.bytesEnded != nil || ahead >= Self.resumeAhead || rendererFull {
                current.starvedSince = nil
                self.current = current
                synchronizer.setRate(1, time: now)
                budget.playing(at: .now)
                set(.playing)
                return
            }
        case .playing:
            publishPosition()
            applyPictureChanges(at: now)
            guard starved else { break }
            if current.bytesEnded != nil, streamEnded(current) { return }
            current.starvedSince = .now
            self.current = current
            synchronizer.setRate(0, time: last)
            set(.buffering)
        default:
            break
        }
        if state == .buffering, let since = current.starvedSince, ContinuousClock.now - since >= RetryPolicy.stallBudget {
            dropped(current.bytesEnded.flatMap { $0 } ?? .stoppedSendingData)
        }
    }

    /// True when the video renderer takes no more for now, so waiting for
    /// more to be queued would wait for ever.
    private var rendererFull: Bool {
        current?.start?.video != nil && !videoLayer.sampleBufferRenderer.isReadyForMoreMediaData
    }

    /// What is queued has played and the bytes ended: a run on the buffer
    /// goes on as `timeshiftRunEnded` says, a film ends, and a live stream
    /// counts as dropped. False when the bytes did not end.
    private func streamEnded(_ current: Current) -> Bool {
        guard let ending = current.bytesEnded else { return false }
        if timeshiftRunEnded() { return true }
        if !isLive, ending == nil {
            synchronizer.rate = 0
            set(.ended)
        } else {
            dropped(ending ?? .stoppedSendingData)
        }
        return true
    }
}
