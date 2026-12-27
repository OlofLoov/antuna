import Foundation

/// A movie or episode fast-forwarding or rewinding at 2, 3 or 4 times real
/// time (player-controls-and-playback-errors/fast-forward-and-rewind-in-a-movie-or-episode).
/// The scan's time runs from where it began at the speed on the caller's
/// clock, kept between the start and the end of the title. The player asks
/// the engine to move there one move at a time, each `moveEvery` after the
/// last one landed, always to the newest time. `shown` is the time of the
/// picture the last move showed, which the bar shows and play starts from.
public struct TitleScan: Sendable, Equatable {
    /// The speeds from fastest back to fastest forward. A step moves one
    /// rung and the ends hold; there is no 1×.
    public static let ladder = [-4, -3, -2, 2, 3, 4]
    /// The shortest time a move's picture stays before the next move starts.
    public static let moveEvery = Duration.milliseconds(500)

    /// Times real time, negative while rewinding.
    public private(set) var speed: Int
    /// Where the scan began, from the start of the title.
    public let origin: Duration
    /// The title's length, nil while the stream does not give it.
    public let length: Duration?
    /// The scan's time at `baseAt`, moved each time the speed changes.
    private var base: Duration
    private var baseAt: ContinuousClock.Instant
    /// The time of the picture the last move showed, the origin before the first.
    public private(set) var shown: Duration
    /// The time last asked of the engine, and when the last move landed.
    private var askedTime: Duration
    private var landedAt: ContinuousClock.Instant
    private var moving = false

    /// A scan at 2×, forward or back, from `origin` at `now`.
    public init(forward: Bool, from origin: Duration, length: Duration?, at now: ContinuousClock.Instant) {
        speed = forward ? 2 : -2
        self.length = length
        self.origin = TitleTimeline(time: origin, length: length).clamped(origin)
        base = self.origin
        baseAt = now
        // The title is already at the origin, so the first move waits for the time to run.
        shown = self.origin
        askedTime = self.origin
        landedAt = now
    }

    public var isForward: Bool { speed > 0 }

    /// 2, 3 or 4.
    public var rate: Int { abs(speed) }

    /// The scan's time at `now`, between the start and the end.
    public func time(at now: ContinuousClock.Instant) -> Duration {
        TitleTimeline(time: .zero, length: length).clamped(base + (now - baseAt) * speed)
    }

    /// One rung toward the future, or toward the past. The time keeps
    /// running from where it is at `now`.
    public mutating func step(forward: Bool, at now: ContinuousClock.Instant) {
        let rung = Self.ladder.firstIndex(of: speed) ?? 0
        let next = min(Self.ladder.count - 1, max(0, rung + (forward ? 1 : -1)))
        base = time(at: now)
        baseAt = now
        speed = Self.ladder[next]
    }

    /// Where the scan ran into, nil while it is between the two.
    public enum End: Sendable, Equatable {
        /// Rewinding reached the start of the title.
        case start
        /// Fast-forwarding reached the end of a title of known length.
        case end
    }

    /// Whether the scan reached the start or the end at `now`.
    public func end(at now: ContinuousClock.Instant) -> End? {
        let time = time(at: now)
        if isForward {
            guard let length, time >= length else { return nil }
            return .end
        }
        return time <= .zero ? .start : nil
    }

    /// The time to ask the engine for at `now`, nil while a move is on
    /// its way, sooner than `moveEvery` after the last one landed, or when
    /// the time has not changed since. Marks the move as on its way.
    public mutating func nextMove(at now: ContinuousClock.Instant) -> Duration? {
        guard !moving else { return nil }
        let time = time(at: now)
        guard now - landedAt >= Self.moveEvery, time != askedTime else { return nil }
        askedTime = time
        moving = true
        return time
    }

    /// The last move's picture shows at `now`; `time` is its time.
    public mutating func moveLanded(showing time: Duration, at now: ContinuousClock.Instant) {
        moving = false
        shown = TitleTimeline(time: .zero, length: length).clamped(time)
        landedAt = now
    }

    // MARK: Text

    /// "2×", "3×" or "4×", next to the direction's glyph.
    public func badge(_ locale: Locale = .autoupdatingCurrent) -> String {
        Words(locale)("\(rate)×")
    }

    /// "Fast-forwarding at 2 times speed" or "Rewinding at 3 times speed", for VoiceOver.
    public func spoken(_ locale: Locale = .autoupdatingCurrent) -> String {
        let words = Words(locale)
        return isForward ? words("Fast-forwarding at \(rate) times speed") : words("Rewinding at \(rate) times speed")
    }
}
