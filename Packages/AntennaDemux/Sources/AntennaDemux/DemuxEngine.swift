@preconcurrency import AVFoundation
import AntennaCore

import AVKit
import CoreMedia
import Foundation
import os

/// The FFmpeg path behind `PlaybackEngine`: raw broadcast streams, Matroska
/// and AVI. FFmpeg demuxes; Apple's sample-buffer renderers decode in
/// hardware and play under one synchronizer clock.
///
/// The picture is drawn into `videoLayer`. Switching, reconnecting and
/// pausing live TV flush the renderers without removing the last image, so
/// the old picture stays until the next first frame. The layer is hidden
/// until the first stream starts and after `stop`, which also removes the
/// image, so it never covers Apple's player when `RoutedEngine` switches to it.
///
/// A stream that played and then drops (its bytes end, fail, or stop for
/// `RetryPolicy.stallBudget`) reconnects under `ReconnectBudget`. Pausing
/// live TV lets the provider's connection go; play opens the channel again
/// at what is on air now. An address that turns out to serve HLS throws
/// `EngineHandoff.toSystemPlayer` for `RoutedEngine` to hand over.
@MainActor
public final class DemuxEngine: PlaybackEngine {
    /// Draws the picture. Screens put it in their view hierarchy.
    public let videoLayer = AVSampleBufferDisplayLayer()
    let audioRenderer = AVSampleBufferAudioRenderer()
    let synchronizer = AVSampleBufferRenderSynchronizer()

    let session: URLSession
    let sleep: @Sendable (Duration) async throws -> Void
    let log: @Sendable (String) -> Void
    private let firstFrameTimeout: Duration

    let stateCast = Broadcast(PlaybackState.idle)
    let presentationCast = Broadcast(PresentationInfo?.none)
    let tracksCast = Broadcast(TrackList.empty)
    private let positionCast = Broadcast(PlaybackPosition.zero)
    let cuesCast = Broadcast([SubtitleCue]())

    /// The TV's mode on Apple TV, shared with Apple's player engine.
    public let display: DisplayMatcher
    /// The last picture held over a switch to or from Apple's player,
    /// shared with that engine. Screens put its layer above both.
    public let hold: FrameHold

    /// Whether the audio renderer runs the clock; false after it stalled.
    var audioOnClock = true
    /// The clock's last reading and since when it has stood there.
    var clockCheck: (time: CMTime, since: ContinuousClock.Instant)?
    /// Hears the audio renderer flush itself; set once in `init`.
    private var soundFlushWatch: SoundFlushWatch?

    struct Current {
        let run: DemuxRun
        let videoFeed: SampleFeed
        let audioFeed: SampleFeed
        var start: DemuxStart?
        /// Set when the bytes ran out: nil for a normal end, or why they stopped.
        var bytesEnded: PlaybackFailure??
        /// When the renderers ran out of buffered media, if they have.
        var starvedSince: ContinuousClock.Instant?
        /// When the clock was set to the run's first frame.
        var clockSet: ContinuousClock.Instant?
        /// Subtitle lines of every text stream not yet over.
        var cues: [TimedCue] = []
        /// Picture changes demuxed ahead of the clock.
        var pictureChanges: [PictureChange] = []
        /// Times the audio renderer failed on this stream.
        var soundFailures = 0
    }

    var request: (url: URL, options: PlaybackOptions)?
    var current: Current?
    /// The last start of the address loaded, kept while a skip reopens it,
    /// so a second skip in a row knows the film can skip and where it counts from.
    var lastStart: DemuxStart?
    /// The film playing, read ahead to disk, kept over skips and reconnects
    /// so a skip within what it holds needs no network.
    var film: FilmReadAhead?
    /// How far ahead a film reads, how much disk it may take and where; tests set their own.
    var filmLimits = FilmReadAhead.Limits()
    /// The buffer of the live channel playing, when its load asked for one.
    var timeshift: TimeshiftSession?
    /// The live buffer set aside while a catch-up programme plays.
    var parked: TimeshiftSession?
    let timeshiftCast = Broadcast(TimeshiftStatus.off)
    /// A frame rate the run found before `open` stored its start.
    var earlyFrameRate: Double?

    /// True while the user scans through channels; see `setScanning(_:)`.
    public internal(set) var isScanning = false
    /// The server and time of the last stream let go, for the tune retry
    /// after a switch (playback-engine/a-channel-that-won-t-start-is-retried-briefly).
    var lastClosed: (host: String?, at: ContinuousClock.Instant)?
    /// The connection of a load still waiting for its response.
    private var connecting: Task<HTTPByteStream, any Error>?
    var reconnect: Task<Void, Never>?
    /// Streams kept open ahead of a zap, by address.
    var standby: [URL: Task<HTTPByteStream, any Error>] = [:]
    var generation = 0
    var wantsPlay = false
    var hasPlayed = false
    /// Play opens the stream again instead of resuming it.
    var reopensOnPlay = false
    var isLive = true
    var budget = ReconnectBudget()
    /// The last moment a live stream showed before it dropped, in the
    /// stream's own times, kept over the reconnect attempts.
    var resumeAfter: CMTime?
    /// The film time on screen when a film dropped, kept over the
    /// reconnect attempts, which open the film there.
    var filmResume: Duration?
    /// A busy server and server errors fail at once instead of being tried
    /// again, while another multi-view tile plays from the same source.
    public var refusalsAreFinal = false {
        didSet { budget.refusalsAreFinal = refusalsAreFinal }
    }
    private var ticker: Task<Void, Never>?

    #if os(iOS) || os(tvOS) || os(macOS)
        var pictureInPicture: AVPictureInPictureController?
        var pictureInPicturePlayback: PictureInPicturePlayback?
        /// Told when the Picture in Picture window opens, closes or restores
        /// the app. The controller holds it weakly.
        public weak var pictureInPictureDelegate: (any AVPictureInPictureControllerDelegate)? {
            didSet { pictureInPicture?.delegate = pictureInPictureDelegate }
        }
    #endif

    /// Frames waiting ahead of the video renderer.
    static let videoLimit = 120
    /// How much must be queued past the clock for buffering to end.
    static let resumeAhead = CMTime(value: 1, timescale: 1)
    /// How long after a run sets its clock the synchronizer may still
    /// report the time from before, so a clock past the last frame counts
    /// as a stall only after this.
    static let clockSettles = Duration.milliseconds(500)
    /// Sound buffers waiting ahead of the audio renderer.
    static let audioLimit = 240
    /// Bytes a stream opened ahead keeps: enough for a keyframe at
    /// broadcast bitrates.
    static let standbyWindow = 4 * 1024 * 1024

    public nonisolated static let logger = Logger(subsystem: "se.codecrave.antenna", category: "playback")

    /// A stream that sends data but no picture for this long fails as
    /// unreadable.
    public static let firstFrameTimeout = Duration.seconds(15)

    /// `sleep` waits between retries and reconnects and times the stall
    /// budget; tests pass a faster one, and a shorter `firstFrameTimeout`.
    /// `log` gets every line the engine logs, made only of the redacted
    /// address and a reason. `display` and `hold` are shared with Apple's
    /// player engine when both play into one screen.
    public init(
        session: URLSession = PlaybackNetwork.makeStreamingSession(),
        sleep: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) },
        firstFrameTimeout: Duration = DemuxEngine.firstFrameTimeout,
        display: DisplayMatcher = DisplayMatcher(),
        hold: FrameHold = FrameHold(),
        log: @escaping @Sendable (String) -> Void = { DemuxEngine.logger.info("\($0, privacy: .public)") }
    ) {
        self.display = display
        self.hold = hold
        self.session = session
        self.sleep = sleep
        self.firstFrameTimeout = firstFrameTimeout
        self.log = log
        synchronizer.addRenderer(videoLayer.sampleBufferRenderer)
        synchronizer.addRenderer(audioRenderer)
        videoLayer.videoGravity = .resizeAspect
        videoLayer.isHidden = true
        soundFlushWatch = watchSoundFlushes()
    }

    /// The demuxing engine behind `engine`: the engine itself, or the
    /// demuxer route of a `RoutedEngine`.
    public static func resolve(_ engine: any PlaybackEngine) -> DemuxEngine? {
        (engine as? DemuxEngine) ?? ((engine as? RoutedEngine)?.demuxer as? DemuxEngine)
    }

    public var state: PlaybackState { stateCast.value }

    public var capabilities: EngineCapabilities {
        #if os(iOS) || os(tvOS) || os(macOS)
            EngineCapabilities(supportsPictureInPicture: AVPictureInPictureController.isPictureInPictureSupported())
        #else
            EngineCapabilities(supportsPictureInPicture: false)
        #endif
    }

    // MARK: Load and stop

    public func load(_ url: URL, options: PlaybackOptions) async throws {
        generation += 1
        let mine = generation
        close()
        request = (url, options)
        lastStart = nil
        wantsPlay = false
        hasPlayed = false
        reopensOnPlay = false
        resumeAfter = nil
        filmResume = nil
        budget = ReconnectBudget(refusalsAreFinal: refusalsAreFinal)
        keepOrRetireTimeshift(for: url, options: options)
        set(.loading)
        do {
            try StreamAddress.check(url)
            try await openAtSavedTime(url, options: options, generation: mine)
            log("demux load \(redacted(url)) ready")
        } catch let failure as PlaybackFailure {
            log("demux load \(redacted(url)) failed: \(failure)")
            guard generation == mine else { throw CancellationError() }
            close()
            set(.failed(failure))
            throw failure
        } catch EngineHandoff.toSystemPlayer {
            guard generation == mine else { throw CancellationError() }
            close()
            set(.idle)
            throw EngineHandoff.toSystemPlayer
        } catch {
            guard generation == mine else { throw CancellationError() }
            throw error
        }
    }

    /// Connects with the tune retry policy, or `retry` when given, or takes
    /// the stream kept open ahead for `url`, and starts a run, returning
    /// once its first frame is queued. Throws `CancellationError` when a
    /// newer load, stop or pause replaced it.
    func open(
        _ url: URL, options: PlaybackOptions, origin: CMTime? = nil, resumeAfter: CMTime? = nil, retry: RetryPolicy? = nil,
        landsOnKeyframe: Bool = false, generation mine: Int
    ) async throws {
        let session = self.session
        let sleep = self.sleep
        if let reader = filmReader(for: url, options: options) {
            return try await startRun(
                reader, url: url, options: options, origin: origin, landsOnKeyframe: landsOnKeyframe, generation: mine)
        }
        let policy = retry ?? RetryPolicy.tune(host: url.host(), lastClosed: lastClosed)
        let tune = policy.refusals(final: refusalsAreFinal)
        let ahead = standby.removeValue(forKey: url)
        let connect = Task {
            if let ahead, let bytes = try? await ahead.value {
                bytes.standbyWindow = nil
                return bytes
            }
            return try await tune.run(sleep: sleep) {
                let bytes = HTTPByteStream(url: url, session: session, asksForRange: options.isLive == false)
                try await bytes.open()
                return bytes
            }
        }
        connecting = connect
        let bytes = try await withTaskCancellationHandler {
            try await connect.value
        } onCancel: {
            connect.cancel()
        }
        if generation == mine { connecting = nil }
        guard generation == mine else {
            bytes.cancel()
            throw CancellationError()
        }
        let source = try await timeshiftSource(bytes, url: url, options: options, generation: mine)
        try await startRun(
            source, url: url, options: options, origin: origin, resumeAfter: resumeAfter, landsOnKeyframe: landsOnKeyframe,
            generation: mine)
    }

    /// Starts a run on `source` and returns once its first frame is queued.
    /// A live run with `resumeAfter` starts after that moment. A film run
    /// with `landsOnKeyframe` starts at the keyframe before its start time
    /// and does not wait for sound.
    func startRun(
        _ source: any DemuxBytes, url: URL, options: PlaybackOptions, origin: CMTime?, resumeAfter: CMTime? = nil,
        landsOnKeyframe: Bool = false, generation mine: Int
    ) async throws {
        let videoFeed = SampleFeed(renderer: videoLayer.sampleBufferRenderer, label: "video", limit: Self.videoLimit)
        let audioFeed = SampleFeed(renderer: audioRenderer, label: "audio", limit: Self.audioLimit)
        let run = DemuxRun(bytes: source, videoFeed: videoFeed, audioFeed: audioFeed)
        listen(to: run, url: url, generation: mine)
        current = Current(run: run, videoFeed: videoFeed, audioFeed: audioFeed)
        videoFeed.start()
        audioFeed.start()
        let startAt = options.startPosition.map { CMTime(seconds: $0.inSeconds, preferredTimescale: 90000) }
        let timeout = firstFrameTimeout
        let waitsForSound = !isScanning && !landsOnKeyframe
        let watchdog = Task {
            try await Task.sleep(for: timeout)
            run.giveUp(.unreadable)
        }
        defer { watchdog.cancel() }
        var start: DemuxStart = try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                run.start(
                    ready: { result in continuation.resume(with: result) },
                    rateFound: { [weak self] rate in
                        Task { @MainActor in self?.frameRateFound(rate, generation: mine) }
                    },
                    waitsForSound: waitsForSound,
                    startAt: startAt,
                    origin: origin,
                    resumeAfter: resumeAfter,
                    options: options,
                    landsOnKeyframe: landsOnKeyframe,
                    ended: { [weak self] failure in
                        Task { @MainActor in self?.bytesEnded(failure, generation: mine) }
                    })
            }
        } onCancel: {
            run.cancel()
        }
        guard generation == mine else { throw CancellationError() }
        if start.frameRate == nil, let rate = earlyFrameRate { start.frameRate = rate }
        earlyFrameRate = nil
        current?.start = start
        lastStart = start
        timeshiftRunStarted(source, at: start.startTime)
        isLive = options.isLive ?? (start.duration == nil)
        videoLayer.isHidden = start.video == nil
        restoreAudioClock()
        synchronizer.setRate(wantsPlay ? 1 : 0, time: start.startTime)
        current?.clockSet = .now
        if !isScanning {
            publishFormat(start)
            matchDisplay(start)
        }
        startTicker()
        // The synchronizer reports the new time a moment after setRate, so
        // the first position comes from the start itself.
        publishPosition(at: start.startTime)
    }

    /// Lets the stream that plays now go: its connection closes and the
    /// renderers are flushed, keeping the last picture and the format.
    func release() {
        connecting?.cancel()
        connecting = nil
        reconnect?.cancel()
        reconnect = nil
        ticker?.cancel()
        ticker = nil
        if current != nil { lastClosed = (request?.url.host(), .now) }
        // Stop feeding and flush before stopping the clock: setting the rate
        // while the renderers still take buffers blocked for seconds.
        current?.run.cancel()
        current = nil
        earlyFrameRate = nil
        synchronizer.rate = 0
    }

    /// Releases the stream and clears what was reported about it.
    func close() {
        release()
        timeshift?.recorder?.cancel()
        timeshift?.recorder = nil
        discardFilm()
        presentationCast.send(nil)
        tracksCast.send(.empty)
        positionCast.send(.zero)
        cuesCast.send([])
    }

    // MARK: Streams

    public func states() async -> AsyncStream<PlaybackState> { stateCast.stream() }
    public func presentation() async -> AsyncStream<PresentationInfo?> { presentationCast.stream() }
    public func tracks() async -> AsyncStream<TrackList> { tracksCast.stream() }
    public func position() async -> AsyncStream<PlaybackPosition> { positionCast.stream() }
    public func subtitleCues() async -> AsyncStream<[SubtitleCue]> { cuesCast.stream() }

}

extension DemuxEngine {
    // MARK: Reporting

    /// Reports where playback is: at `time` on the stream's clock, or now.
    func publishPosition(at time: CMTime? = nil) {
        guard let current, let start = current.start else { return }
        let elapsed = CMTimeSubtract(time ?? synchronizer.currentTime(), start.origin)
        guard elapsed.isNumeric else { return }
        let duration = start.duration.map { Duration.seconds($0.seconds) }
        positionCast.send(
            PlaybackPosition(
                time: .seconds(max(0, elapsed.seconds)), duration: duration, isLive: isLive, canSkip: !isLive && start.canSeek))
    }

    /// Four times a second while a stream is open.
    func startTicker() {
        ticker?.cancel()
        ticker = Task { [weak self] in
            while !Task.isCancelled {
                self?.tick()
                try? await Task.sleep(for: .milliseconds(250))
            }
        }
    }
}
