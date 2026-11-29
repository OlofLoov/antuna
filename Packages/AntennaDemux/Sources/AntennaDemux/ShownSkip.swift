import CoreMedia
import Foundation

/// Drops what a live stream sends again after a reconnect
/// (playback-engine/a-reconnect-never-goes-back).
///
/// Providers often start a new connection with the last seconds they hold
/// of the channel, so its first pictures are ones the viewer saw before the
/// drop. `through` is the last moment shown, in the stream's own times.
/// Packets up to it are dropped, and the run starts at the first keyframe
/// after it. A new connection that starts after `through`, or more than
/// `reach` before it, is on another timeline or needs no skip and plays as
/// it comes. A skip that has not reached `through` after `patience` stops,
/// so a provider that sends the old part slowly still plays.
struct ShownSkip {
    /// The furthest back a new connection's first packet may be for its
    /// times to count as the same timeline as the old one.
    static let reach = CMTime(value: 120, timescale: 1)
    /// How long the skip may hold the start back.
    static let patience = Duration.seconds(4)

    let through: CMTime
    private var deadline: ContinuousClock.Instant?
    /// True once the skip is done; every packet plays from then on.
    private(set) var isOver = false

    init(through: CMTime) {
        self.through = through
    }

    /// Whether to drop a packet at `time`. `watched` is true for the
    /// picture and sound streams; `ends` is true for a packet that can start
    /// the run on its own: a keyframe of the picture, or sound when there
    /// is no picture.
    mutating func drops(time: CMTime, watched: Bool, ends: Bool, now: ContinuousClock.Instant = .now) -> Bool {
        guard !isOver else { return false }
        guard let deadline else {
            guard watched, time.isNumeric else { return false }
            guard time <= through, CMTimeSubtract(through, time) <= Self.reach else {
                isOver = true
                return false
            }
            self.deadline = now + Self.patience
            return true
        }
        if now >= deadline {
            isOver = true
            return false
        }
        guard time.isNumeric else { return true }
        guard time > through else { return true }
        if ends { isOver = true }
        return false
    }
}

/// What a run tells the engine for the next reconnect, read on the main
/// actor while the run's thread writes it.
final class ResumeMarks: @unchecked Sendable {
    private let lock = NSLock()
    private var heldShift = CMTime.zero
    private var heldOnlyShown = false

    /// The run's times less the stream's own, for the picture, or the sound
    /// of a stream without one. Zero until the stream's times jump.
    var shift: CMTime {
        get { lock.withLock { heldShift } }
        set { lock.withLock { heldShift = newValue } }
    }

    /// True when the run ended before it started because everything it
    /// read was dropped by its `resumeAfter`.
    var sentOnlyShown: Bool {
        get { lock.withLock { heldOnlyShown } }
        set { lock.withLock { heldOnlyShown = newValue } }
    }
}
