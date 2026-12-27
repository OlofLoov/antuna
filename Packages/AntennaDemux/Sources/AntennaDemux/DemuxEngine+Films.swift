import AntennaCore
import CoreMedia
import CoreVideo
import Foundation

extension DemuxEngine {
    /// Moves a film to `time` from its start
    /// (playback-engine/films-start-where-you-left-off-skip-and-end). A time
    /// past the end, or past the film's last picture, finishes the film and
    /// fetches nothing more until play starts it again from the beginning.
    /// Throws `SeekRefusal.live` for live TV and `.notSeekable` for a film
    /// whose server cannot skip.
    public func seek(to time: Duration) async throws {
        _ = try await move(to: time, landsOnKeyframe: false)
    }

    /// Moves a film to the keyframe at or before `time` and returns once its
    /// picture shows, or `shownWait` has passed, with the keyframe's time
    /// (player-controls-and-playback-errors/fast-forward-and-rewind-in-a-movie-or-episode).
    /// Nothing is decoded hidden on the way, so the next step cannot flush
    /// the picture before it shows. Throws the `PlaybackFailure` that failed
    /// the film, and `CancellationError` when a newer move, load or stop
    /// replaced it.
    public func seekToKeyframe(near time: Duration) async throws -> Duration {
        try await move(to: time, landsOnKeyframe: true)
    }

    /// The longest a keyframe move waits for its picture to show.
    static let shownWait = Duration.seconds(1)

    private func move(to time: Duration, landsOnKeyframe: Bool) async throws -> Duration {
        // While an earlier skip reopens the film, the start it had stands in.
        guard let start = current?.start ?? lastStart, let request else { throw SeekRefusal.notSeekable }
        guard !isLive else { throw SeekRefusal.live }
        guard start.canSeek else { throw SeekRefusal.notSeekable }
        if let length = start.duration, time.inSeconds >= length.seconds {
            generation += 1
            release()
            set(.ended)
            return .seconds(length.seconds)
        }
        generation += 1
        let mine = generation
        let playing = state == .playing || state == .buffering
        let origin = start.origin
        let shownBefore = landsOnKeyframe ? videoLayer.sampleBufferRenderer.displayedPixelBuffer() : nil
        resumeAfter = nil
        filmResume = nil
        release()
        if playing { set(.buffering) }
        var options = request.options
        options.startPosition = time
        log("demux seek \(redacted(request.url)) to \(Int(time.inSeconds))s")
        do {
            // The run just let go was this film's, so the switch retry's long waits do not apply.
            try await open(
                request.url, options: options, origin: origin, retry: .seek, landsOnKeyframe: landsOnKeyframe, generation: mine)
            // A pause while loading or reconnecting set play to reopen the
            // film where it was loaded; it is open at the move now.
            reopensOnPlay = false
            // Where the reopened film starts, so a skip that lands elsewhere shows in the log.
            let landed = current?.start.map { CMTimeSubtract($0.startTime, $0.origin).seconds }
            if let landed { log("demux seek \(redacted(request.url)) ready at \(String(format: "%.1f", landed))s") }
            if landsOnKeyframe, current?.start?.video != nil { try await waitForPicture(after: shownBefore, generation: mine) }
            return landed.map { .seconds(max(0, $0)) } ?? time
        } catch is PastTheLastPicture {
            guard generation == mine else { return try superseded(landsOnKeyframe, time) }
            log("demux seek \(redacted(request.url)) past the last picture")
            release()
            set(.ended)
            return time
        } catch let failure as PlaybackFailure {
            guard generation == mine else { return try superseded(landsOnKeyframe, time) }
            log("demux seek \(redacted(request.url)) failed: \(failure)")
            set(.failed(failure))
            if landsOnKeyframe { throw failure }
            return time
        } catch {
            return try superseded(landsOnKeyframe, time)
        }
    }

    /// A move a newer one replaced: a skip returns quietly, a step of
    /// fast-forward says so.
    private func superseded(_ landsOnKeyframe: Bool, _ time: Duration) throws -> Duration {
        if landsOnKeyframe { throw CancellationError() }
        return time
    }

    /// Waits until the video renderer shows a picture other than `before`,
    /// for at most `shownWait`. A renderer that showed nothing before, as
    /// one not on screen, is not waited for.
    private func waitForPicture(after before: CVPixelBuffer?, generation mine: Int) async throws {
        guard let before else { return }
        let renderer = videoLayer.sampleBufferRenderer
        let deadline = ContinuousClock.now + Self.shownWait
        while ContinuousClock.now < deadline {
            guard generation == mine else { throw CancellationError() }
            if let shown = renderer.displayedPixelBuffer(), shown !== before { return }
            try await Task.sleep(for: .milliseconds(10))
        }
        log("demux seek picture not shown within \(Self.shownWait)")
    }

    /// Opens `url` at the saved time in `options`, or from the beginning
    /// when nothing plays after that time, as for a saved time past the end.
    func openAtSavedTime(
        _ url: URL, options: PlaybackOptions, resumeAfter: CMTime? = nil, generation mine: Int
    ) async throws {
        do {
            try await open(url, options: options, resumeAfter: resumeAfter, generation: mine)
        } catch is PastTheLastPicture {
            guard generation == mine else { throw CancellationError() }
            release()
            var fromStart = options
            fromStart.startPosition = nil
            try await open(url, options: fromStart, generation: mine)
        }
    }
}

/// A film run's answer when the bytes ended before its saved time or skip
/// target, with no picture at or after it to start from.
struct PastTheLastPicture: Error {}

extension DemuxEngine {
    /// The bytes a film's first run reads: a read-ahead to disk when the
    /// server skips and gave the length and the device has room
    /// (playback-engine/films-read-ahead-to-disk), the connection otherwise.
    /// Live TV, and a load that does not say it is a film, read the connection.
    func filmSource(_ bytes: HTTPByteStream, url: URL, options: PlaybackOptions) -> any DemuxBytes {
        guard options.isLive == false,
            let film = FilmReadAhead.make(bytes, url: url, session: session, limits: filmLimits)
        else {
            return SeekableSource(bytes, url: url, session: session)
        }
        self.film = film
        return film.reader()
    }

    /// A reader over the film read ahead for `url`, for a skip or a
    /// reconnect. Nil when there is none, and after its download failed for
    /// good, which deletes it so the film starts over from a new connection.
    func filmReader(for url: URL, options: PlaybackOptions) -> FilmReader? {
        guard options.isLive == false, options.timeshift == nil, let film, film.url == url else { return nil }
        guard film.isUsable else {
            discardFilm()
            return nil
        }
        return film.reader()
    }

    /// Stops the film's download and deletes what it read ahead.
    func discardFilm() {
        film?.discard()
        film = nil
    }
}

extension Duration {
    /// The duration in seconds, as a Double.
    var inSeconds: Double {
        Double(components.seconds) + Double(components.attoseconds) / 1e18
    }
}
