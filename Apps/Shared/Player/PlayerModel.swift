import AntennaCore
import Foundation
import Observation

/// The channel the player is showing and the names its messages use.
struct PlayerSubject: Equatable, Sendable {
    var channel: Channel
    /// The source's display name, such as "Acme TV".
    var source: String
    /// The channel's number in the catalogue, nil when it has none.
    var number: ChannelNumber?

    /// "104 Sport One", or the name alone without a number.
    var line: String {
        [number.map(\.description), channel.name].compactMap(\.self).joined(separator: " ")
    }
}

/// What the player draws over the picture while it waits for data.
enum PlayerWaiting: Equatable, Sendable {
    /// Loading or waiting for data for more than half a second.
    case spinner
    /// The spinner with a line saying the source sends data slowly.
    case slow(caption: String)
    /// The spinner with a line saying the connection dropped and is coming
    /// back, a few seconds into a reconnect.
    case reconnecting(caption: String)

    var caption: String? {
        switch self {
        case .spinner: nil
        case .slow(let caption), .reconnecting(let caption): caption
        }
    }
}

/// Player state every platform shares (player-controls-and-playback-errors
/// capability): the spinner and its slow-source line, the reconnect line,
/// the failure and its message, and loading the same channel again on Try
/// again, when the network returns or when a missing login arrives.
///
/// The screen that tunes channels owns one, tells it about each tune with
/// `tuned(_:)` and gives it `reload`, which loads a channel again without
/// counting as a channel change.
@MainActor @Observable
final class PlayerModel {
    struct Dependencies {
        var engine: any PlaybackEngine
        var device: FailureMessage.Device = .current
        var sleep: @MainActor (Duration) async throws -> Void = { try await Task.sleep(for: $0) }
        var now: @MainActor () -> Date = { .now }
        var network: NetworkWatch = .system
        var log: PlayerLog = .system
        var spinnerDelay = Duration.milliseconds(500)
        var slowDelay = Duration.seconds(10)
        var reconnectLineDelay = Duration.seconds(3)
        var loginCheck = Duration.seconds(5)
        /// Where the Mac keeps its volume; nil where the system sets the volume.
        var volume: PlayerVolumeStore? = PlayerVolumeStore.current
        /// Sets the engines' level and mute; nil sets them on `engine`.
        var applyVolume: (@MainActor (Float, Bool) -> Void)?
        /// Yields true while the stream plays on AirPlay; nil asks `engine`.
        var airPlay: (@MainActor () -> AsyncStream<Bool>)?
        /// The Picture in Picture window; nil watches `engine`'s.
        var pictureInPicture: PictureInPictureHooks?
        /// Yields true while the sound route is an AirPlay device; nil
        /// follows the device's own route where it has one.
        var airPlayRoute: (@MainActor () -> AsyncStream<Bool>)?
        /// Prepares an HLS link on Apple's player for the AirPlay list, or
        /// closes it with nil; nil uses `engine`'s player.
        var prepareHLS: (@MainActor (URL?) -> Void)?
        var failures: HLSFailureStore = .shared
        var offers: XtreamHLSOffers = .shared
        var airPlayWait = AirPlayHandoff.waitFor
    }

    /// The channel on screen, nil before the first tune.
    private(set) var subject: PlayerSubject?
    /// The engine's state, as last reported.
    private(set) var state: PlaybackState = .idle
    /// The spinner, the slow line or the reconnect line; nil while nothing waits.
    private(set) var waiting: PlayerWaiting?
    /// Why the channel stopped, nil unless the error shows.
    private(set) var failure: PlaybackFailure?
    /// When the failed attempt happened.
    private(set) var failedAt: Date?
    /// The channel on screen is the one the app tuned by itself at launch,
    /// it has not played, and the user has done nothing since.
    private(set) var atLaunch = false
    /// The stream's audio and subtitle tracks, as last reported.
    var tracks = TrackList.empty
    /// The picture and sound format, nil until the first frame.
    var presentation: PresentationInfo?
    /// The path that plays the stream.
    var route = EngineRouter.Route.demuxer
    /// The file type of the address playing, such as "ts" for an HLS
    /// channel that fell back; nil when the engine does not say.
    var loadedExtension: String?
    /// The Apple TV info panel's open tab, nil while it is closed.
    var panel: PanelTab?
    /// The audio and subtitles list is open on iPhone, iPad or Mac.
    var pickerOpen = false
    /// The language track names are written in; tests pin English.
    var locale = Locale.autoupdatingCurrent
    /// The Mac's sound level, 0 to 1.
    private(set) var volume: Float = 1
    private(set) var muted = false
    /// The stream plays on an AirPlay device.
    private(set) var airPlayActive = false
    /// The picture plays in the Picture in Picture window.
    private(set) var pictureInPictureActive = false
    /// The picture plays outside the app's own screens, in the Picture in
    /// Picture window or on an AirPlay device.
    var playsElsewhere: Bool { pictureInPictureActive || airPlayActive }
    /// How often the AirPlay list opened; the UI tests read it.
    private(set) var airPlayListOpenings = 0
    /// Bumped when a source's HLS fails, so the AirPlay button reads `canSendHLS` again.
    var hlsRefusals = 0

    /// Loads the channel again. The owner sets it.
    @ObservationIgnored var reload: @MainActor (Channel) -> Void = { _ in }
    /// True once the login of the source with this id is in the Keychain.
    /// The owner sets it.
    @ObservationIgnored var hasLogin: @MainActor (UUID) -> Bool = { _ in true }
    /// Told each time the Picture in Picture window opens or ends. The owner sets it.
    @ObservationIgnored var pictureInPictureChanged: @MainActor (Bool) -> Void = { _ in }

    @ObservationIgnored let engine: any PlaybackEngine
    /// Pause, rewind and back to live for the channel on screen.
    @ObservationIgnored let timeshift: TimeshiftModel
    @ObservationIgnored let dependencies: Dependencies
    /// When the channel plays as HLS for AirPlay.
    @ObservationIgnored var handoff = AirPlayHandoff()
    @ObservationIgnored var handoffWait: Task<Void, Never>?
    @ObservationIgnored private var waitTimer: Task<Void, Never>?
    /// True from a drop until the stream plays, pauses, ends or fails: the
    /// engine's loading, buffering and further attempts in between keep
    /// the spinner and the reconnect line as they are.
    @ObservationIgnored private var reconnecting = false
    @ObservationIgnored private var recovery: Task<Void, Never>?
    @ObservationIgnored private let pictureInPicture: PictureInPictureHooks

    init(_ dependencies: Dependencies) {
        self.dependencies = dependencies
        engine = dependencies.engine
        timeshift = TimeshiftModel(.init(engine: dependencies.engine, sleep: dependencies.sleep))
        pictureInPicture = dependencies.pictureInPicture ?? .app(dependencies.engine)
        if let store = dependencies.volume {
            volume = store.restored()
            applyVolume()
        }
    }

    // MARK: Volume

    /// Sets the Mac's level and keeps it on this device. Moving the level
    /// unmutes.
    func setVolume(_ level: Float) {
        volume = min(1, max(0, level))
        muted = false
        volumeChanged()
    }

    /// M on a Mac, and the mute button.
    func toggleMute() {
        muted.toggle()
        volumeChanged()
    }

    /// Command-Up and Command-Down.
    func stepVolume(up: Bool) {
        setVolume(volume + (up ? PlayerVolumeStore.step : -PlayerVolumeStore.step))
    }

    /// Sets the engines to the level and mute shown, as when multi-view
    /// hands its kept tile back.
    func restoreVolume() {
        applyVolume()
    }

    private func volumeChanged() {
        applyVolume()
        dependencies.volume?.write(volume: volume, muted: muted)
    }

    private func applyVolume() {
        if let apply = dependencies.applyVolume {
            apply(volume, muted)
        } else {
            engine.setVolume(volume, muted: muted)
        }
    }

    /// Follows the Picture in Picture window until the calling task ends.
    func observePictureInPicture() async {
        for await active in pictureInPicture.activity() {
            let changed = active != pictureInPictureActive
            pictureInPictureActive = active
            if changed { pictureInPictureChanged(active) }
        }
    }

    /// Follows whether the stream plays on AirPlay, the sound route and the
    /// HLS fallbacks until the calling task ends.
    func observeAirPlay() async {
        await withTaskGroup(of: Void.self) { group in
            group.addTask { await self.observeExternalPlayback() }
            group.addTask { await self.observeAirPlayRoute() }
            group.addTask { await self.observeHLSFallbacks() }
        }
    }

    private func observeExternalPlayback() async {
        let updates = dependencies.airPlay?() ?? engine.airPlayActivity()
        for await active in updates {
            airPlayActive = active
            airPlayChanged(.externalPlayback(active))
        }
    }

    func airPlayListOpened(preparesPlayer: Bool) {
        airPlayListOpenings += 1
        airPlayChanged(.pickerOpened(preparesPlayer: preparesPlayer))
    }

    var device: FailureMessage.Device { dependencies.device }

    /// The title and explanation for the failure, naming the source.
    var message: FailureMessage? {
        failure.map { FailureMessage($0, source: subject?.source ?? Self.unnamedSource, device: device) }
    }

    static let unnamedSource = "The provider"

    /// The launch channel failed about itself before it played, with no
    /// press since: the screen shows its list in place of the error, and
    /// `failure` stays set for when the error shows
    /// (session-restore-and-recently-watched/a-channel-that-fails-at-launch-gives-way-to-the-list).
    var launchQuiet: Bool {
        atLaunch && failure?.isAboutTheChannel == true
    }

    /// The tune just made was the app's own at launch. Call after `tuned(_:)`.
    func tunedAtLaunch() {
        #if DEBUG
            if UITestingRecents.errorAtLaunch { return }
        #endif
        atLaunch = subject != nil
    }

    /// The user touched the picture, closed the banner or pressed Menu:
    /// a failure from here on shows its error.
    func endLaunchQuiet() {
        atLaunch = false
    }

    // MARK: Engine

    /// Follows the engine's state, tracks and picture format until the
    /// calling task ends.
    func run() async {
        await withTaskGroup(of: Void.self) { group in
            group.addTask { await self.observeStates() }
            group.addTask { await self.observeDetails() }
            group.addTask { await self.timeshift.run() }
        }
    }

    private func observeStates() async {
        for await state in await engine.states() {
            stateChanged(state)
        }
    }

    func tracksChanged(_ list: TrackList) {
        tracks = list
    }

    func presentationChanged(_ info: PresentationInfo?) async {
        presentation = info
        route = await currentRoute()
        loadedExtension = await (engine as? RoutedEngine)?.loadedExtension
    }

    func stateChanged(_ new: PlaybackState) {
        state = new
        switch new {
        case .loading, .buffering:
            if waitTimer == nil, !reconnecting { startWaiting() }
        case .reconnecting:
            startReconnecting()
        case .failed(let reason):
            // A catch-up start that fails falls back to live with no error
            // (timeshift-catch-up-and-start-over/when-the-provider-s-catch-up-fails).
            guard !timeshift.ignoresFailures else { return stopWaiting() }
            fail(reason)
        case .playing:
            atLaunch = false
            stopWaiting()
        case .paused, .idle, .ended:
            stopWaiting()
        }
    }

    /// A load threw `failure`. Engines report the same through their
    /// state; this covers a load that throws first.
    func loadFailed(_ failure: PlaybackFailure) {
        guard self.failure != failure else { return }
        fail(failure)
    }

    // MARK: Tuning

    /// A channel was tuned, or the player stopped with nil. Any error,
    /// recovery and wait for the old channel go.
    func tuned(_ new: PlayerSubject?) {
        if new?.channel != subject?.channel {
            // A new channel starts fresh (player-controls-and-playback-errors/choose-audio-and-subtitles).
            closeOverlays()
            tracks = .empty
            presentation = nil
            timeshift.channelChanged()
            airPlayTuned(new?.channel)
        }
        subject = new
        atLaunch = false
        clearFailure()
        stopWaiting()
        if new != nil { startWaiting() }
    }

    /// The playing channel's details changed, as when the fresh list
    /// replaces the channel started at launch. Tracks, the wait and any
    /// error stay as they are.
    func retitle(_ new: PlayerSubject) {
        subject = new
    }

    /// Try again: the same channel loads once more without counting as a
    /// channel change, the error goes and the spinner shows at once
    /// (player-controls-and-playback-errors/try-again-or-recover-on-its-own).
    func retry() {
        guard let subject else { return }
        dependencies.log.write("retry")
        atLaunch = false
        clearFailure()
        stopWaiting()
        waiting = .spinner
        startSlowTimer()
        reload(subject.channel)
    }

    // MARK: Waiting

    private func startWaiting() {
        waitTimer?.cancel()
        waiting = nil
        let delay = dependencies.spinnerDelay
        waitTimer = Task { [weak self] in
            guard let self else { return }
            do { try await dependencies.sleep(delay) } catch { return }
            guard !Task.isCancelled else { return }
            waiting = .spinner
            await waitForSlow()
        }
    }

    /// A drop: the spinner shows over the held picture at once, and the
    /// line saying the connection is coming back follows after
    /// `reconnectLineDelay`, or at once when the slow line already shows
    /// (player-controls-and-playback-errors/a-dropped-stream-shows-that-it-is-reconnecting).
    private func startReconnecting() {
        guard !reconnecting else { return }
        reconnecting = true
        waitTimer?.cancel()
        let line = PlayerWaiting.reconnecting(caption: PlayerStatusText.reconnecting())
        if case .slow = waiting {
            waiting = line
            return
        }
        waiting = .spinner
        let delay = dependencies.reconnectLineDelay
        waitTimer = Task { [weak self] in
            guard let self else { return }
            do { try await dependencies.sleep(delay) } catch { return }
            guard !Task.isCancelled, reconnecting else { return }
            waiting = line
        }
    }

    private func startSlowTimer() {
        waitTimer?.cancel()
        waitTimer = Task { [weak self] in await self?.waitForSlow() }
    }

    private func waitForSlow() async {
        do { try await dependencies.sleep(dependencies.slowDelay) } catch { return }
        guard !Task.isCancelled, waiting == .spinner else { return }
        waiting = .slow(caption: PlayerStatusText.slowSource(subject?.source ?? Self.unnamedSource))
    }

    private func stopWaiting() {
        waitTimer?.cancel()
        waitTimer = nil
        waiting = nil
        reconnecting = false
    }

    // MARK: Failure and recovery

    private func fail(_ reason: PlaybackFailure) {
        stopWaiting()
        guard subject != nil else { return }
        dependencies.log.write("playback failed: \(reason.logName)")
        // The panel, the picker and the Picture in Picture window close
        // before the error shows in the app
        // (player-controls-and-playback-errors/a-failed-stream-says-what-went-wrong).
        closeOverlays()
        pictureInPicture.stop()
        failure = reason
        failedAt = dependencies.now()
        recovery?.cancel()
        switch reason {
        case .offline: recovery = Task { [weak self] in await self?.reloadWhenOnline() }
        case .loginNotOnDevice: recovery = Task { [weak self] in await self?.reloadWhenLoginArrives() }
        default: recovery = nil
        }
    }

    private func closeOverlays() {
        panel = nil
        pickerOpen = false
    }

    private func clearFailure() {
        recovery?.cancel()
        recovery = nil
        failure = nil
        failedAt = nil
    }

    /// Loads again once the connection comes back after being gone.
    private func reloadWhenOnline() async {
        var wasOffline = false
        for await online in dependencies.network.updates() {
            guard !Task.isCancelled else { return }
            if !online {
                wasOffline = true
            } else if wasOffline {
                dependencies.log.write("connection returned")
                return retry()
            }
        }
    }

    /// Looks for the login every few seconds and loads again once it is there.
    private func reloadWhenLoginArrives() async {
        while !Task.isCancelled {
            if let source = subject?.channel.sourceID, hasLogin(source) {
                dependencies.log.write("login arrived")
                return retry()
            }
            do { try await dependencies.sleep(dependencies.loginCheck) } catch { return }
        }
    }
}
