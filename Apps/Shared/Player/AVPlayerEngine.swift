import AVFoundation
import AVKit
import AntennaCore
import AntennaDemux
import Foundation
import os

/// Apple's player behind `PlaybackEngine`. It plays HLS and the files the
/// system can read; `DemuxEngine` plays the rest.
///
/// Before each open it probes the address once through the ephemeral
/// playback session, so refusals map to the same reasons the demuxer will
/// give, and HLS at a raw-looking address plays as HLS.
@MainActor
final class AVPlayerEngine: PlaybackEngine {
    /// What is open now.
    struct Stream: Sendable {
        var url: URL
        var options: PlaybackOptions
        var isLive: Bool
        /// False for a film whose server cannot skip.
        var canSeek: Bool
    }

    let player = AVPlayer()
    let session: URLSession
    let sleep: @Sendable (Duration) async throws -> Void
    let log: @Sendable (String) -> Void

    let stateCast = Broadcast(PlaybackState.idle)
    let presentationCast = Broadcast(PresentationInfo?.none)
    let tracksCast = Broadcast(TrackList.empty)
    let positionCast = Broadcast(PlaybackPosition.zero)
    let cuesCast = Broadcast([SubtitleCue]())

    /// The last address asked for, kept to start it again after a pause
    /// during loading or reconnecting, or after a film ended.
    var request: (url: URL, options: PlaybackOptions)?
    var stream: Stream?
    var generation = 0
    var wantsPlay = false
    var hasPlayed = false
    /// Play starts the stream again instead of resuming it.
    var reopensOnPlay = false
    var budget = ReconnectBudget()
    /// A busy server and server errors fail at once instead of being tried
    /// again, while another multi-view tile plays from the same source.
    var refusalsAreFinal = false {
        didSet { budget.refusalsAreFinal = refusalsAreFinal }
    }
    /// The tallest picture an HLS stream may pick, nil for no limit.
    /// Multi-view tiles hold it at 1080.
    var maximumVideoHeight: Int? {
        didSet { player.currentItem.map(applyMaximumVideoHeight) }
    }
    var reconnect: Task<Void, Never>?
    var opening: Task<Stream, any Error>?
    var stallWatch: Task<Void, Never>?
    var firstFrameWatch: Task<Void, Never>?
    var itemObservation: NSKeyValueObservation?
    var itemTokens: [any NSObjectProtocol] = []
    var playerObservation: NSKeyValueObservation?
    var timeObserver: Any?
    var pictureInPicture: AVPictureInPictureController?
    #if os(iOS) || os(tvOS) || os(macOS)
        /// Told when the Picture in Picture window opens, closes or restores
        /// the app. The controller holds it weakly.
        weak var pictureInPictureDelegate: (any AVPictureInPictureControllerDelegate)? {
            didSet { pictureInPicture?.delegate = pictureInPictureDelegate }
        }
    #endif
    /// Copies the picture on screen for `hold` when the item goes.
    var videoOutput: AVPlayerItemVideoOutput?
    /// The sound and subtitle choices of the item on the player.
    var selection: MediaSelection?
    var legibleRelay: LegibleRelay?
    var presentationObservations: [NSKeyValueObservation] = []

    /// The TV's mode on Apple TV, shared with the demuxing engine.
    let display: DisplayMatcher
    /// The last picture while the next item opens, shared with the
    /// demuxing engine.
    let hold: FrameHold

    /// Data but no picture for this long fails the stream as unreadable.
    static let firstFrameTimeout = Duration.seconds(15)

    /// An item that is not ready to play after this long times out, and
    /// the tune retry policy tries again.
    static let readyTimeout = Duration.seconds(15)
    let readyTimeout: Duration

    /// How long Apple's player takes to close the old connection after its
    /// item is removed. It closes it from another process, so the engine
    /// waits this long before it opens the next one. Measured at under 100 ms
    /// on a Mac.
    static let releaseGrace = Duration.milliseconds(200)

    /// A skip lands within this of its target.
    static let seekTolerance = CMTime(value: 1, timescale: 2)

    nonisolated static let logger = Logger(subsystem: "se.codecrave.antenna", category: "playback")

    /// `sleep` waits between retries and times the stall budget; tests pass
    /// a faster one, and a shorter or longer `readyTimeout`. `log` gets every line the
    /// engine logs, each made only of the redacted address and a reason.
    init(
        session: URLSession = PlaybackNetwork.makeSession(),
        sleep: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) },
        readyTimeout: Duration = AVPlayerEngine.readyTimeout,
        display: DisplayMatcher = DisplayMatcher(),
        hold: FrameHold = FrameHold(),
        log: @escaping @Sendable (String) -> Void = { AVPlayerEngine.logger.info("\($0, privacy: .public)") }
    ) {
        self.readyTimeout = readyTimeout
        self.display = display
        self.hold = hold
        self.session = session
        self.sleep = sleep
        self.log = log
        // Apple's player stores a stream server's cookies in the shared
        // storage even when it sends none, and a cookie can carry the token.
        // Nothing else in the app uses the shared storage.
        HTTPCookieStorage.shared.cookieAcceptPolicy = .never
        // Sound and subtitles follow `TrackChoice`, not the system's choice.
        player.appliesMediaSelectionCriteriaAutomatically = false
        playerObservation = player.observe(\.timeControlStatus) { [weak self] _, _ in
            Task { @MainActor in self?.timeControlChanged() }
        }
        timeObserver = player.addPeriodicTimeObserver(forInterval: CMTime(value: 1, timescale: 2), queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.publishPosition(onlyWhilePlaying: true) }
        }
    }

    /// The Apple player engine behind `engine`: the engine itself, or the
    /// system route of a `RoutedEngine`.
    static func resolve(_ engine: any PlaybackEngine) -> AVPlayerEngine? {
        (engine as? AVPlayerEngine) ?? ((engine as? RoutedEngine)?.system as? AVPlayerEngine)
    }

    /// Draws this engine's picture into `layer`, and lets it continue in
    /// Picture in Picture.
    func attach(to layer: AVPlayerLayer) {
        if layer.player !== player { layer.player = player }
        #if os(iOS) || os(tvOS) || os(macOS)
            guard AVPictureInPictureController.isPictureInPictureSupported(), pictureInPicture?.playerLayer !== layer else { return }
            let controller = AVPictureInPictureController(playerLayer: layer)
            #if os(iOS)
                controller?.canStartPictureInPictureAutomaticallyFromInline = true
            #endif
            controller?.requiresLinearPlayback = stream?.isLive ?? true
            controller?.delegate = pictureInPictureDelegate
            pictureInPicture = controller
        #endif
    }

    /// True while the picture plays, or can go on playing, in the Picture in
    /// Picture window once the app leaves the screen.
    var continuesInPictureInPicture: Bool {
        guard let pictureInPicture else { return false }
        return pictureInPicture.isPictureInPictureActive || pictureInPicture.isPictureInPicturePossible
    }

    var state: PlaybackState { stateCast.value }

    var capabilities: EngineCapabilities {
        #if os(iOS) || os(tvOS) || os(macOS)
            EngineCapabilities(supportsPictureInPicture: AVPictureInPictureController.isPictureInPictureSupported())
        #else
            EngineCapabilities(supportsPictureInPicture: false)
        #endif
    }

    // MARK: Load and stop

    func load(_ url: URL, options: PlaybackOptions) async throws {
        generation += 1
        let mine = generation
        let hadItem = player.currentItem != nil
        let lastClosed = hadItem ? (host: request?.url.host(), at: ContinuousClock.now) : nil
        closeStream()
        request = (url, options)
        stream = nil
        wantsPlay = false
        hasPlayed = false
        reopensOnPlay = false
        budget = ReconnectBudget(refusalsAreFinal: refusalsAreFinal)
        set(.loading)
        log("load \(redacted(url))")
        do {
            try StreamAddress.check(url)
        } catch {
            log("failed \(redacted(url)) \(PlaybackFailure.unreadable)")
            set(.failed(.unreadable))
            throw PlaybackFailure.unreadable
        }
        let refusals = refusalsAreFinal
        let task = Task { [weak self, sleep] in
            if hadItem { try await Task.sleep(for: Self.releaseGrace) }
            let tune = RetryPolicy.tune(host: url.host(), lastClosed: lastClosed)
            return try await tune.refusals(final: refusals).run(sleep: sleep) { [weak self] in
                guard let self else { throw CancellationError() }
                return try await self.open(url, options: options, startAt: options.startPosition, generation: mine)
            }
        }
        opening = task
        do {
            let opened = try await task.value
            guard generation == mine else { throw CancellationError() }
            opening = nil
            stream = opened
            if wantsPlay { startPlayback() }
        } catch let failure as PlaybackFailure {
            guard generation == mine else { throw CancellationError() }
            log("failed \(redacted(url)) \(failure)")
            closeStream()
            set(.failed(failure))
            throw failure
        } catch EngineHandoff.toDemuxer {
            guard generation == mine else { throw CancellationError() }
            log("handoff \(redacted(url)) to the demuxer")
            closeStream()
            set(.idle)
            throw EngineHandoff.toDemuxer
        } catch {
            guard generation == mine else { throw CancellationError() }
            throw error
        }
    }

    func stop() async {
        await handOver()
        hold.clear()
    }

    /// Stops and leaves the last picture in `hold` for the demuxing engine's
    /// first frame.
    func handOver() async {
        generation += 1
        closeStream()
        display.letGo()
        request = nil
        stream = nil
        wantsPlay = false
        hasPlayed = false
        reopensOnPlay = false
        set(.idle)
    }

    // MARK: Play and pause

    func play() async {
        switch state {
        case .loading:
            wantsPlay = true
            if stream != nil { startPlayback() }
        case .paused where reopensOnPlay, .ended:
            await startAgain()
        case .paused:
            wantsPlay = true
            if let stream, stream.isLive, let edge = player.currentItem?.seekableTimeRanges.last?.timeRangeValue.end, edge.isNumeric {
                // Live TV continues from what is on air now. Right after a
                // pause the range can still be empty, and seeking to an
                // invalid time throws; the player then resumes where it is.
                await player.currentItem?.seek(to: edge, toleranceBefore: .positiveInfinity, toleranceAfter: .zero)
            }
            player.play()
        case .idle, .playing, .buffering, .reconnecting, .failed:
            return
        }
    }

    func pause() async {
        switch state {
        case .loading, .reconnecting:
            // Stops the attempts; play starts the stream again.
            generation += 1
            closeStream()
            stream = nil
            wantsPlay = false
            reopensOnPlay = true
            set(.paused)
        case .playing, .buffering:
            wantsPlay = false
            stallWatch?.cancel()
            player.pause()
            reopensOnPlay = stream.map { !$0.isLive && !$0.canSeek } ?? false
            set(.paused)
            publishPosition(onlyWhilePlaying: false)
        case .idle, .paused, .ended, .failed:
            return
        }
    }

    /// Loads the last address again from its start and plays it.
    func startAgain() async {
        guard let request else { return }
        var options = request.options
        if state == .ended { options.startPosition = nil }
        do {
            try await load(request.url, options: options)
        } catch {
            return
        }
        await play()
    }

    // MARK: Seek

    /// Moves a film to `time`, within `seekTolerance`. Throws
    /// `CancellationError` when a newer seek or load replaced this one
    /// before it finished.
    func seek(to time: Duration) async throws {
        _ = try await move(to: time, before: Self.seekTolerance, after: Self.seekTolerance)
    }

    /// Moves a film to the whole picture at or before `time`, as a step of
    /// fast-forward or rewind does, and returns the time it shows
    /// (player-controls-and-playback-errors/fast-forward-and-rewind-in-a-movie-or-episode).
    func seekToKeyframe(near time: Duration) async throws -> Duration {
        try await move(to: time, before: .positiveInfinity, after: .zero)
    }

    private func move(to time: Duration, before: CMTime, after: CMTime) async throws -> Duration {
        // A pause while loading or reconnecting closed the stream; the move
        // sets where play opens it again.
        if stream == nil, reopensOnPlay, state == .paused, let request, request.options.isLive != true {
            self.request?.options.startPosition = time
            positionCast.send(PlaybackPosition(time: time, duration: positionCast.value.duration, isLive: false, canSkip: true))
            return time
        }
        guard let stream, let item = player.currentItem else { throw SeekRefusal.notSeekable }
        guard !stream.isLive else { throw SeekRefusal.live }
        // A ready item of a server that skips can move even while its
        // seekable ranges are still empty, as during buffering after a skip.
        guard stream.canSeek, item.status == .readyToPlay else { throw SeekRefusal.notSeekable }
        let target = CMTime(seconds: time.seconds, preferredTimescale: 600)
        if item.duration.isNumeric, target >= item.duration {
            finish()
            return .seconds(item.duration.seconds)
        }
        let finished = await item.seek(to: target, toleranceBefore: before, toleranceAfter: after)
        guard finished, player.currentItem === item else { throw CancellationError() }
        publishPosition(onlyWhilePlaying: false)
        let now = item.currentTime()
        return now.isNumeric ? .seconds(now.seconds) : time
    }

    // MARK: Streams

    func states() async -> AsyncStream<PlaybackState> { stateCast.stream() }
    func presentation() async -> AsyncStream<PresentationInfo?> { presentationCast.stream() }
    func tracks() async -> AsyncStream<TrackList> { tracksCast.stream() }
    func position() async -> AsyncStream<PlaybackPosition> { positionCast.stream() }
    func subtitleCues() async -> AsyncStream<[SubtitleCue]> { cuesCast.stream() }
}

extension Duration {
    /// This duration in seconds, with its fraction.
    var seconds: Double {
        Double(components.seconds) + Double(components.attoseconds) / 1e18
    }
}
