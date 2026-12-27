import AntennaCore
import Foundation

extension TitleTransport {
    /// What became of one step of a scan.
    enum Moved: Equatable, Sendable {
        /// Its picture shows; the time is the picture's.
        case landed(Duration)
        /// A newer move or load took over before it landed.
        case replaced
        /// The server cannot skip.
        case refused
        /// The title failed; the error shows.
        case failed
    }

    /// Whether the engine can move the title now. While it loads or
    /// reconnects, moves wait (player-controls-and-playback-errors/move-around-in-a-movie-or-episode).
    var canMove: Bool {
        switch state {
        case .playing, .paused, .buffering, .ended: true
        case .idle, .loading, .reconnecting, .failed: false
        }
    }

    /// Whether a scan can start: the title plays, is paused or buffers.
    /// Pausing a title that loads or reconnects closes its stream.
    var canScan: Bool {
        switch state {
        case .playing, .paused, .buffering: true
        case .idle, .loading, .reconnecting, .ended, .failed: false
        }
    }

    /// The times the controls show, at the target while one is set.
    var times: Transport.Times {
        let timeline = timeline
        let shown = shownTime
        return Transport.Times(
            elapsed: timeline.elapsedText(at: shown), remaining: timeline.remainingText(at: shown),
            fraction: timeline.fraction(of: shown), spoken: timeline.spokenText(at: shown))
    }

    /// The badge of the scan running, in the language of `locale`; nil when none.
    func shownScan(_ locale: Locale) -> Transport.Scan? {
        scan.map { Transport.Scan(forward: $0.isForward, badge: $0.badge(locale), spoken: $0.spoken(locale)) }
    }

    /// The Next episode button or the Up next card, kept away while a scan runs
    /// (player-controls-and-playback-errors/fast-forward-and-rewind-in-a-movie-or-episode).
    func upNext(_ shown: ShelfPlayback.UpNextShown?) -> ShelfPlayback.UpNextShown? {
        isScanning ? nil : shown
    }
}
