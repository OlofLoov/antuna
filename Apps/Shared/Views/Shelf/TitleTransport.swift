import AntennaCore
import Foundation
import Observation

/// Moving around in the movie or episode on screen, shared by every
/// platform (player-controls-and-playback-errors/move-around-in-a-movie-or-episode,
/// player-controls-and-playback-errors/the-movie-controls-show-and-hide):
/// the time the engine reports, skips, the target of a drag or a slide,
/// fast-forward and rewind
/// (player-controls-and-playback-errors/fast-forward-and-rewind-in-a-movie-or-episode),
/// and when the controls show.
@MainActor @Observable
final class TitleTransport {
    struct Dependencies {
        var engine: any PlaybackEngine
        /// Moves the title to a time and returns false when its server cannot skip.
        var seek: @MainActor (Duration) async -> Bool
        /// One step of fast-forward or rewind: moves to the whole picture at
        /// or before a time and says where it landed. Without it a step moves
        /// with `seek` and lands on the time asked.
        var scanMove: (@MainActor (Duration) async -> Moved)?
        /// How long the controls stay after an input while the title plays.
        var hold = TitleTransport.hold
        var sleep: @MainActor (Duration) async throws -> Void = { try await Task.sleep(for: $0) }
        /// Called for every press, tap, click, key and pointer move, so the
        /// run of episodes without input starts again (up-next/still-watching).
        var input: @MainActor () -> Void = {}
        /// The clock a scan's time runs on.
        var now: @MainActor () -> ContinuousClock.Instant = { .now }
        /// How often a scan updates its time on screen and checks for its next move.
        var scanTick = Duration.milliseconds(250)
    }

    /// How long the controls stay after an input while playing: the Live
    /// player's 3 seconds, and 5 on Apple TV, where the bar is read from the couch.
    nonisolated static var hold: Duration {
        #if os(tvOS)
            .seconds(5)
        #else
            ControlsTimer.touchHold
        #endif
    }

    /// Said for a few seconds when the server cannot skip.
    nonisolated static let cannotSkip: LocalizedStringResource = "This stream can't skip"

    /// The last position the engine reported.
    private(set) var position = PlaybackPosition.zero
    private(set) var state = PlaybackState.loading
    /// Where a skip goes, until the engine is there. Skips pressed while a
    /// move is on its way count from it.
    private(set) var pending: Duration?
    /// The time a drag or a slide points at, nil when none.
    private(set) var target: Duration?
    private(set) var controlsShown = true
    /// The fast-forward or rewind running, nil when none.
    private(set) var scan: TitleScan?
    /// A line said for a few seconds after a refused skip.
    private var said: LocalizedStringResource?
    /// Keeps the controls up while a track list is open or VoiceOver runs.
    var held = false {
        didSet {
            if oldValue, !held, controlsShown { show(after: .touch) }
        }
    }

    @ObservationIgnored private let dependencies: Dependencies
    @ObservationIgnored private var hiding: Task<Void, Never>?
    @ObservationIgnored private var noticeTimer: Task<Void, Never>?
    /// True while a move is on its way to the engine.
    @ObservationIgnored private var moving = false
    /// The move to send once the one on its way lands or the title can move.
    @ObservationIgnored private var queued: (time: Duration, thenPlay: Bool)?
    /// Where a slide on Apple TV started from.
    @ObservationIgnored private var slideBase: Duration?
    @ObservationIgnored private var lastInput = ControlsTimer.Input.touch
    @ObservationIgnored private var scanning: Task<Void, Never>?
    /// Counts scans, so a move that lands after its scan ended changes nothing.
    @ObservationIgnored private var scans = 0
    /// Whether the title played when the scan began, so Menu or Escape plays it again.
    @ObservationIgnored private var scanFromPlay = false
    /// A drag that stopped a scan plays from where it ends.
    @ObservationIgnored private var dragPlays = false

    init(_ dependencies: Dependencies) {
        self.dependencies = dependencies
    }

    /// Follows the engine's position and state until the calling task ends.
    func follow() async {
        let engine = dependencies.engine
        show(after: .touch)
        await withTaskGroup(of: Void.self) { group in
            group.addTask {
                for await position in await engine.position() {
                    await self.positionChanged(position)
                }
            }
            group.addTask {
                for await state in await engine.states() {
                    await self.stateChanged(state)
                }
            }
        }
    }

    func positionChanged(_ value: PlaybackPosition) {
        position = value
    }

    func stateChanged(_ value: PlaybackState) {
        let wasPaused = isPaused
        state = value
        if controlsShown, wasPaused != isPaused { show(after: lastInput) }
        if case .failed = value {
            queued = nil
            pending = nil
        }
        sendQueued()
    }

    // MARK: Reading

    /// The time on screen and the title's length; a skip on its way counts as there.
    var timeline: TitleTimeline {
        TitleTimeline(time: pending ?? position.time, length: position.duration)
    }

    /// The time the controls show: the target of a drag or slide, the
    /// picture a scan shows, or the timeline's.
    var shownTime: Duration {
        target ?? scan?.shown ?? timeline.time
    }

    /// "This stream can't skip" whenever the controls show for a title
    /// whose server cannot skip, and for a few seconds after a refused
    /// skip; nil otherwise.
    var notice: LocalizedStringResource? {
        if let said { return said }
        return controlsShown && !position.canSkip ? Self.cannotSkip : nil
    }

    /// False once the engine said the title's server cannot skip.
    var canSkip: Bool {
        position.canSkip
    }

    /// True once the engine reported where the title is.
    var hasStarted: Bool {
        position.duration != nil || position.time > .zero
    }

    var isPaused: Bool {
        switch state {
        case .paused, .ended: true
        default: false
        }
    }

    /// True while a slide on Apple TV or a drag holds a target time.
    var isScrubbing: Bool {
        target != nil
    }

    var isScanning: Bool {
        scan != nil
    }

    // MARK: Moving

    /// Back or forward 10 seconds from what is on screen. While a scan
    /// runs it steps the scan's speed instead.
    func skip(forward: Bool) {
        dependencies.input()
        if var stepped = scan {
            show(after: .touch)
            stepped.step(forward: forward, at: dependencies.now())
            scan = stepped
            return
        }
        move(to: timeline.skipped(forward: forward))
    }

    /// A finger or pointer at `fraction` of the scrubber: the shown time
    /// follows it. A drag stops a scan where it is.
    func drag(to fraction: Double) {
        dependencies.input()
        guard canSkip, let time = timeline.time(at: fraction) else { return }
        if isScanning {
            endScan()
            dragPlays = true
        }
        target = time
    }

    /// The drag ended: one seek to where it stopped, keeping play or pause,
    /// or playing when the drag stopped a scan.
    func endDrag() {
        guard let target else { return }
        self.target = nil
        let plays = dragPlays
        dragPlays = false
        move(to: target, thenPlay: plays)
    }

    /// A finger came down on the Apple TV touch surface. While paused it
    /// starts moving a target from the one on screen; while playing it only
    /// shows the bar.
    func beginSlide() {
        dependencies.input()
        show(after: .touch)
        guard !isScanning, isPaused, canSkip, timeline.length != nil else { return slideBase = nil }
        slideBase = shownTime
        target = shownTime
    }

    /// The finger moved `slide` of the surface's width since it came down.
    func slide(by slide: Double) {
        dependencies.input()
        show(after: .touch)
        guard let slideBase, let time = timeline.slid(from: slideBase, by: slide) else { return }
        target = time
    }

    /// The finger lifted; the target stays until select or Menu.
    func endSlide() {
        slideBase = nil
    }

    /// Left or right while a target shows on Apple TV: the target moves 10 seconds.
    func nudge(forward: Bool) {
        guard let target else { return }
        show(after: .touch)
        let offset = forward ? TitleTimeline.skip : .zero - TitleTimeline.skip
        self.target = timeline.clamped(target + offset)
    }

    /// Select or play/pause on Apple TV: plays from the target when one is
    /// set, or from the scan's time, otherwise plays or pauses.
    func select() {
        dependencies.input()
        if isScrubbing {
            commit()
        } else {
            playPause()
        }
    }

    /// A click left or right on Apple TV: moves the target when one is set,
    /// otherwise skips.
    func click(forward: Bool) {
        dependencies.input()
        if isScrubbing {
            nudge(forward: forward)
        } else {
            skip(forward: forward)
        }
    }

    /// Select or play/pause with a target: plays from it.
    func commit() {
        guard let target else { return }
        self.target = nil
        slideBase = nil
        move(to: target, thenPlay: true)
    }

    /// Menu with a target: it goes away and the title stays where it paused.
    func cancelScrub() {
        dependencies.input()
        target = nil
        slideBase = nil
        show(after: .touch)
    }

    /// Asks the engine for `time`, then plays when `thenPlay`. One move is
    /// on its way at a time: a move asked for meanwhile, or while the title
    /// loads or reconnects, waits, and a newer one replaces it, so skips in
    /// a row make one move to where they add up to. `pending` holds the
    /// time until the last move lands.
    private func move(to time: Duration, thenPlay: Bool = false) {
        show(after: .touch)
        guard canSkip else {
            if thenPlay { Task { await dependencies.engine.play() } }
            return say(Self.cannotSkip)
        }
        if case .failed = state { return }
        pending = time
        queued = (time, thenPlay || (queued?.thenPlay ?? false))
        sendQueued()
    }

    /// Sends the move waiting, unless one is on its way or the title cannot move yet.
    private func sendQueued() {
        guard !moving, canMove, let next = queued else { return }
        queued = nil
        moving = true
        let seek = dependencies.seek
        let engine = dependencies.engine
        Task {
            let moved = await seek(next.time)
            if next.thenPlay { await engine.play() }
            moving = false
            guard moved else {
                queued = nil
                pending = nil
                return say(Self.cannotSkip)
            }
            if queued == nil {
                pending = nil
            } else {
                sendQueued()
            }
        }
    }

    /// Plays a paused title and pauses a playing one; the controls show.
    /// While a scan runs it plays from the scan's time.
    func playPause() {
        dependencies.input()
        show(after: .touch)
        if isScanning { return playFromScan() }
        let engine = dependencies.engine
        let paused = isPaused
        Task { paused ? await engine.play() : await engine.pause() }
    }

    // MARK: Showing

    /// Shows the controls and hides them after the hold, unless paused, held
    /// or the pointer is over the picture.
    func show(after input: ControlsTimer.Input) {
        lastInput = input
        hiding?.cancel()
        if input != .pointerLeft { controlsShown = true }
        guard controlsShown, let delay = ControlsTimer.delay(after: input, isPaused: isPaused, touchHold: dependencies.hold) else {
            return
        }
        let sleep = dependencies.sleep
        hiding = Task { [weak self] in
            do { try await sleep(delay) } catch { return }
            guard let self, !Task.isCancelled, !held, !isScrubbing, !isScanning else { return }
            controlsShown = false
        }
    }

    /// A tap on the picture while the controls show.
    func hide() {
        hiding?.cancel()
        guard !held else { return }
        controlsShown = false
    }

    /// Shows the controls when hidden and hides them when shown.
    func toggle() {
        dependencies.input()
        if controlsShown {
            hide()
        } else {
            show(after: .touch)
        }
    }

    private func say(_ text: LocalizedStringResource) {
        said = text
        noticeTimer?.cancel()
        let sleep = dependencies.sleep
        noticeTimer = Task { [weak self] in
            do { try await sleep(.seconds(3)) } catch { return }
            self?.said = nil
        }
    }
}

extension TitleTransport {
    // MARK: Scanning

    /// A held press, long press or Shift-arrow: starts a scan at 2x from
    /// the time on screen, or steps the one running. The title pauses
    /// under the scan, so there is no sound. A title that cannot skip says
    /// so. One that loads, reconnects, failed or ended does not scan, nor
    /// one with a target set, except a target set by the touch still on
    /// the Apple TV surface, which goes.
    func beginScan(forward: Bool) {
        guard !isScanning else { return skip(forward: forward) }
        dependencies.input()
        show(after: .touch)
        guard canSkip else { return say(Self.cannotSkip) }
        guard canScan else { return }
        if slideBase != nil {
            target = nil
            slideBase = nil
        }
        guard !isScrubbing else { return }
        scans += 1
        let mine = scans
        let timeline = timeline
        scanFromPlay = !isPaused
        scan = TitleScan(forward: forward, from: timeline.time, length: timeline.length, at: dependencies.now())
        let engine = dependencies.engine
        scanning = Task { [weak self] in
            await engine.pause()
            await self?.runScan(mine)
        }
    }

    /// Select, play/pause, play or Space during a scan: plays from the
    /// picture it shows, the time on the bar.
    func playFromScan() {
        guard let scan else { return }
        let time = scan.shown
        endScan()
        move(to: time, thenPlay: true)
    }

    /// Menu or Escape during a scan: back to where it began, playing if
    /// the title played then.
    func cancelScan() {
        dependencies.input()
        guard let scan else { return }
        let plays = scanFromPlay
        endScan()
        move(to: scan.origin, thenPlay: plays)
    }

    /// Checks the scan every tick, asks for a move when its pace allows,
    /// and stops at the start or the end, or when the title failed.
    private func runScan(_ mine: Int) async {
        let sleep = dependencies.sleep
        while mine == scans, var current = scan {
            // A move past the film's last picture finishes it.
            if state == .ended { return endScan() }
            if case .failed = state { return endScan() }
            let now = dependencies.now()
            if let end = current.end(at: now) { return reached(end, of: current) }
            // A skip still on its way lands first.
            if !moving, queued == nil, let time = current.nextMove(at: now) {
                scan = current
                startMove(to: time, scan: mine)
            }
            do { try await sleep(dependencies.scanTick) } catch { return }
        }
    }

    /// One move of a scan. The bar shows the picture it lands on. A refused
    /// move ends the scan, says so and plays on if the title played; a
    /// failed one ends it under the error.
    private func startMove(to time: Duration, scan mine: Int) {
        let seek = dependencies.seek
        let scanMove = dependencies.scanMove
        let engine = dependencies.engine
        let now = dependencies.now
        Task { [weak self] in
            let moved: Moved
            if let scanMove {
                moved = await scanMove(time)
            } else {
                moved = await seek(time) ? .landed(time) : .refused
            }
            guard let self, mine == scans, let shown = scan?.shown else { return }
            switch moved {
            case .landed(let landed):
                scan?.moveLanded(showing: landed, at: now())
            case .replaced:
                scan?.moveLanded(showing: shown, at: now())
            case .refused:
                let plays = scanFromPlay
                endScan()
                say(Self.cannotSkip)
                if plays { await engine.play() }
            case .failed:
                endScan()
            }
        }
    }

    /// The end finishes the title as a skip past it does; asking the
    /// engine to play after that would start it again. The start plays.
    private func reached(_ end: TitleScan.End, of scan: TitleScan) {
        endScan()
        switch end {
        case .end: move(to: scan.length ?? scan.time(at: dependencies.now()))
        case .start: move(to: .zero, thenPlay: true)
        }
    }

    private func endScan() {
        scans += 1
        scanning?.cancel()
        scanning = nil
        scan = nil
        show(after: .touch)
    }
}
