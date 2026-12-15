import AntennaCore
import SwiftUI

/// A movie or episode full screen over the section. Close on iPhone, iPad
/// and Mac, or Menu on Apple TV, saves the place and goes back to the
/// poster that started it (movies-and-series-browsing/resume-where-you-left-off).
/// The transport shows the time and moves it
/// (player-controls-and-playback-errors/move-around-in-a-movie-or-episode;
/// `iPhone-Title-Player-Transport`, `iPad-Title-Player-Transport`,
/// `TV-Title-Player-Transport`, `TV-Title-Player-Scrub`), and fast-forwards
/// and rewinds it (player-controls-and-playback-errors/fast-forward-and-rewind-in-a-movie-or-episode;
/// `TV-Title-Player-Scan`, `iPhone-Title-Player-Scan`). The audio and
/// subtitle lists sit top right on iPhone, iPad and Mac. On Apple TV they
/// are a panel opened from the bar's Audio and Subtitles button or by
/// holding select (`iPhone-Title-Player-Tracks`, `iPad-Title-Player-Tracks`,
/// `TV-Title-Player-Tracks`, `TV-Title-Player-TracksButton`;
/// player-controls-and-playback-errors/choose-audio-and-subtitles-in-a-movie-or-episode).
/// Near the end of an episode the Next episode button and the Up next card
/// sit bottom right (up-next capability).
struct ShelfPlayerView: View {
    let playback: ShelfPlayback
    let target: ShelfPlayback.Target
    @Environment(\.locale) private var locale

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.black.ignoresSafeArea()
            PlayerSurfaceView(engine: playback.engine)
                .overlay { PlayerSubtitles(engine: playback.engine, raised: raised) }
                .ignoresSafeArea()
                .accessibilityElement()
                .accessibilityLabel(title)
                .accessibilityIdentifier("\(target.title.kind.prefix).player")
            if let failure = playback.failure {
                TitleFailure(failure: failure, title: title, retry: { playback.retry() }, close: { Task { await playback.close() } })
            } else if let transport = playback.transport {
                #if os(tvOS)
                    TitleRemoteLayer(playback: playback, transport: transport, title: title)
                        .id(ObjectIdentifier(transport))
                #else
                    TitleTouchLayer(playback: playback, transport: transport, kind: target.title.kind.prefix)
                        .id(ObjectIdentifier(transport))
                #endif
            }
        }
        .overlay {
            #if DEBUG
                UITestingShelf.Probe(engine: playback.engine)
            #endif
        }
    }

    /// Points the subtitles move up while the controls cover the bottom.
    private var raised: CGFloat {
        guard playback.transport?.controlsShown == true else { return 0 }
        #if os(tvOS)
            return 220
        #else
            return 70
        #endif
    }

    private var title: String {
        switch target {
        case .movie(let movie): movie.name
        case .episode(let episode, let series): "\(series.name), \(ShelfText.episodeCode(episode) ?? episode.title)"
        case .trailer(_, let title): Words(locale)("\(title.name), trailer")
        }
    }
}

#if os(tvOS)
    /// The Siri Remote over the playing title. The picture takes focus so
    /// select, Menu and play/pause reach it; the panel takes focus while
    /// open. Select and play/pause play and pause, or play from the target
    /// of a slide or a scan. Holding left or right starts a scan, and clicks
    /// while it runs change its speed. Menu puts a target back, goes back to
    /// where a scan began, or closes the title. The Next episode button
    /// takes focus from the picture when it shows, so select plays the next
    /// episode. Down reaches it while it shows, then the bar's Audio
    /// and Subtitles button, which opens the panel on Subtitles. Holding
    /// select opens it on Audio. A hint layer for the remote goes between
    /// the bar and the panel.
    private struct TitleRemoteLayer: View {
        let playback: ShelfPlayback
        let transport: TitleTransport
        let title: String
        @FocusState private var focus: TitlePanelFocus?
        /// True from a down that sends focus to the bar's button until focus
        /// leaves it. Only then can the button take focus, so the focus
        /// engine never moves to it on its own and holds the bar up.
        @State private var tracksReachable = false
        /// False while the Next episode button or the bar's button has focus.
        @State private var pictureReachable = true
        /// True once the viewer moved focus off the Next episode button
        /// with Back, up or down. It then does not take focus again until it
        /// goes and comes back.
        @State private var declined = false
        @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
        @Environment(\.locale) private var locale
        @Environment(\.layoutDirection) private var direction

        var body: some View {
            let panel = playback.tracks?.panel
            let upNext = panel == nil ? transport.upNext(playback.upNext) : nil
            let card = transport.isScrubbing ? nil : upNext?.card
            let takesFocus = TitleRemoteMoves.takesFocus(
                focus: focus, buttonShows: upNext?.isButton == true, declined: declined, scrubbing: transport.isScrubbing)
            ZStack {
                HoldButton(click: transport.select, hold: { openPanel(on: .audio) }) {
                    Color.clear
                }
                .buttonStyle(FocusHolderStyle())
                .disabled(panel != nil || card != nil || !pictureReachable)
                .focused($focus, equals: .picture)
                .controlHints(
                    transport.isScanning
                        ? .titleScan : .titlePlayer(scrubbing: transport.isScrubbing, nextEpisode: upNext?.isButton == true)
                )
                .task(id: pictureReachable) { if pictureReachable { focus = .picture } }
                .onExitCommand { menu() }
                .onPlayPauseCommand { transport.select() }
                // Down reaches the Next episode button, then the bar's button; left
                // and right stay skips (up-next/up-next-on-the-siri-remote).
                .onMoveCommand { move($0, nextEpisode: upNext?.isButton == true) }
                .accessibilityHidden(true)
                if transport.controlsShown, panel == nil {
                    Transport.Bar(
                        title: title, times: transport.times, isPaused: transport.isPaused, target: target,
                        scan: transport.shownScan(locale)
                    ) {
                        if let tracks = playback.tracks {
                            tracksButton(tracks, nextEpisode: upNext?.isButton == true)
                        }
                    }
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .transition(.opacity)
                }
                if let notice = transport.notice {
                    Transport.Notice(text: Words(locale)(notice))
                        .frame(maxHeight: .infinity, alignment: .top)
                        .padding(.top, 60)
                }
                if let upNext {
                    nextEpisode(upNext, card: card)
                        .padding(.trailing, 80)
                        .padding(.bottom, transport.controlsShown ? 230 : 60)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                        .transition(.opacity)
                }
                if let tracks = playback.tracks, panel != nil {
                    TitleTVPanel(tracks: tracks, focus: $focus)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                        .onExitCommand { closePanel() }
                        .transition(.move(edge: .top))
                }
            }
            .ignoresSafeArea()
            .background {
                TitleRemote(
                    active: panel == nil,
                    click: { transport.click(forward: direction.isTrailing(right: $0)) },
                    held: { transport.beginScan(forward: direction.isTrailing(right: $0)) },
                    slideBegan: { transport.beginSlide() },
                    slid: { transport.slide(by: direction.towardTrailing($0)) },
                    slideEnded: { transport.endSlide() }
                )
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
            .animation(.easeOut(duration: 0.25), value: transport.controlsShown)
            .animation(.easeOut(duration: 0.25), value: upNext)
            // The bar stays while VoiceOver runs or its button has focus.
            .onChange(of: voiceOver || focus == .tracks, initial: true) { _, holds in
                transport.held = holds
            }
            .onChange(of: focus) { _, new in
                if new != .tracks { tracksReachable = false }
                if new == .tracks || new == .nextEpisode || new == .playNow { pictureReachable = false }
            }
            // The card takes focus on Play now; when it or the button goes,
            // focus goes back to the picture.
            .onChange(of: card != nil) { _, shows in
                if shows {
                    focus = .playNow
                } else if focus == .playNow {
                    backToPicture()
                }
            }
            .onChange(of: upNext == nil) { _, gone in
                if gone, focus == .nextEpisode || focus == .playNow { backToPicture() }
            }
            // The button takes focus when it shows, so select plays the next
            // episode (up-next/up-next-on-the-siri-remote).
            .task(id: takesFocus) {
                if takesFocus { focus = .nextEpisode }
            }
            .onChange(of: playback.upNext?.isButton == true) { _, button in
                if !button { declined = false }
            }
        }

        /// The button in the last minute, the card in the last 15 seconds.
        @ViewBuilder
        private func nextEpisode(_ upNext: ShelfPlayback.UpNextShown, card: NextEpisode.Content?) -> some View {
            if let card {
                NextEpisode.Card(content: card) {
                    NextEpisode.PlayNow(title: upNext.primary) { playback.playNext() }
                        .focused($focus, equals: .playNow)
                }
                .controlHints(.upNext(asking: upNext.isAsking))
                .onExitCommand {
                    playback.cancelUpNext()
                    backToPicture()
                }
                .onPlayPauseCommand { transport.playPause() }
            } else if upNext.isButton {
                // With a slide's target on the bar, select and Back act on
                // the target as they do on the picture.
                NextEpisode.Button {
                    if TitleRemoteMoves.selectPlaysNext(scrubbing: transport.isScrubbing) {
                        playback.playNext()
                    } else {
                        transport.select()
                    }
                }
                .focused($focus, equals: .nextEpisode)
                .controlHints(transport.isScrubbing ? .titlePlayer(scrubbing: true, nextEpisode: true) : .nextEpisodeButton)
                .onExitCommand {
                    if transport.isScrubbing { return transport.cancelScrub() }
                    declined = true
                    backToPicture()
                }
                .onPlayPauseCommand { transport.select() }
                .onMoveCommand { move($0, nextEpisode: true) }
            }
        }

        /// The Audio and Subtitles button at the end of the bar's title row
        /// (player-controls-and-playback-errors/audio-and-subtitles-from-the-bar-on-apple-tv).
        private func tracksButton(_ tracks: TitleTracks, nextEpisode: Bool) -> some View {
            Transport.TracksButton(subtitlesOn: tracks.subtitlesOn, isAvailable: tracks.hasTrackChoices, reachable: tracksReachable) {
                openPanel(on: .subtitles)
            }
            .focused($focus, equals: .tracks)
            .controlHints(.titleTracksButton)
            .onExitCommand { backToPicture() }
            .onPlayPauseCommand { transport.playPause() }
            .onMoveCommand { move($0, nextEpisode: nextEpisode) }
            // Focus moves once the button is on screen and enabled.
            .task(id: tracksReachable) {
                if tracksReachable { focus = .tracks }
            }
        }

        /// Up and down between the picture, the Next episode button and the
        /// bar's button. Down always shows the bar.
        private func move(_ direction: MoveCommandDirection, nextEpisode: Bool) {
            let next: TitlePanelFocus?
            switch direction {
            case .down:
                playback.noteInput()
                transport.show(after: .touch)
                next = TitleRemoteMoves.down(from: focus, nextEpisode: nextEpisode, hasChoices: playback.tracks?.hasTrackChoices == true)
            case .up:
                next = TitleRemoteMoves.up(from: focus, nextEpisode: nextEpisode)
            default:
                return
            }
            if focus == .nextEpisode, next != nil, next != .nextEpisode { declined = true }
            if next == .tracks {
                tracksReachable = true
            } else if next == .picture {
                backToPicture()
            } else if let next {
                focus = next
            }
        }

        /// The slide's target on the bar and its time, nil when none.
        private var target: (fraction: Double, time: String)? {
            guard let time = transport.target, let fraction = transport.timeline.fraction(of: time) else { return nil }
            return (fraction, transport.timeline.elapsedText(at: time))
        }

        private func menu() {
            if transport.isScrubbing { return transport.cancelScrub() }
            if transport.isScanning { return transport.cancelScan() }
            Task { await playback.close() }
        }

        /// Opens the panel on `tab` with focus on it: Audio from the hold,
        /// Subtitles from the bar's button.
        private func openPanel(on tab: PanelTab) {
            guard let tracks = playback.tracks else { return }
            playback.noteInput()
            tracks.panel = tab
            focus = .segment(tab)
        }

        /// Focus back on the picture. While a button below it has focus the
        /// picture cannot take focus, so a swipe down from the Next episode
        /// button reaches the bar instead of the full-screen picture; it
        /// comes back here first.
        private func backToPicture() {
            if pictureReachable {
                focus = .picture
            } else {
                pictureReachable = true
            }
        }

        private func closePanel() {
            playback.tracks?.panel = nil
            backToPicture()
        }
    }
#else
    /// Touch, pointer and keys over the playing title. A tap shows and
    /// hides the controls, a double tap on either half skips 10 seconds on
    /// iPhone and iPad, and the pointer shows them on a Mac. Holding back
    /// 10 or forward 10 scans. Left, right and Space skip and pause from a
    /// keyboard, Shift-Left and Shift-Right scan; Escape ends a scan or closes.
    private struct TitleTouchLayer: View {
        let playback: ShelfPlayback
        let transport: TitleTransport
        /// "movies" or "series", for the Close button's identifier.
        let kind: String
        @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
        @Environment(\.locale) private var locale
        @Environment(\.layoutDirection) private var direction
        @Environment(\.publishesMenuCommands) private var inMenus
        @State private var width: CGFloat = 0

        var body: some View {
            let pickerOpen = playback.tracks?.pickerOpen ?? false
            let upNext = transport.upNext(playback.upNext)
            ZStack(alignment: .topLeading) {
                surface
                if transport.controlsShown {
                    Palette.scrimTint.opacity(0.35)
                        .ignoresSafeArea()
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                    Transport.Controls(
                        times: transport.times, isPaused: transport.isPaused, scan: transport.shownScan(locale),
                        playPause: { transport.playPause() },
                        skip: { transport.skip(forward: $0) },
                        beginScan: { transport.beginScan(forward: $0) },
                        drag: { transport.drag(to: $0) },
                        endDrag: { transport.endDrag() })
                    close
                    if let tracks = playback.tracks {
                        TitleTrackButtons(tracks: tracks)
                            .padding(16)
                            .frame(maxWidth: .infinity, alignment: .trailing)
                    }
                }
                if let notice = transport.notice {
                    Transport.Notice(text: Words(locale)(notice))
                        .frame(maxWidth: .infinity)
                        .padding(.top, 72)
                }
                if let upNext {
                    nextEpisode(upNext)
                        .padding(.trailing, 16)
                        .padding(.bottom, transport.controlsShown ? 76 : 24)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                        .transition(.opacity)
                }
            }
            .background { keys(pickerOpen: pickerOpen, cardShows: upNext?.card != nil) }
            .menuCommand(\.playbackCommands, menuCommands(pickerOpen: pickerOpen))
            .animation(.easeOut(duration: 0.2), value: upNext)
            .animation(.easeOut(duration: 0.2), value: transport.controlsShown)
            .onChange(of: voiceOver || pickerOpen, initial: true) { _, holds in
                transport.held = holds
            }
        }

        private var surface: some View {
            Color.clear
                .contentShape(Rectangle())
                .onGeometryChange(for: CGFloat.self) {
                    $0.size.width
                } action: {
                    width = $0
                }
                #if os(iOS)
                    .onTapGesture(count: 2) { location in
                        transport.skip(forward: direction.isTrailing(right: location.x > width / 2))
                    }
                #endif
                .onTapGesture { transport.toggle() }
                .onContinuousHover { phase in
                    playback.noteInput()
                    switch phase {
                    case .active: transport.show(after: .touch)
                    case .ended: transport.show(after: .pointerLeft)
                    }
                }
                .accessibilityHidden(true)
        }

        private var close: some View {
            Button {
                Task { await playback.close() }
            } label: {
                Image(systemName: "xmark")
                    .font(.boardStyle(17, weight: .semibold))
                    .foregroundStyle(Palette.text)
                    .frame(width: 30, height: 30)
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.circle)
            .controlSize(.large)
            .padding(16)
            .accessibilityLabel("Close")
            .accessibilityIdentifier("\(kind).player.close")
        }

        /// The button in the last minute, the card with Play now and
        /// Cancel in the last 15 (up-next/up-next-counts-down).
        @ViewBuilder
        private func nextEpisode(_ upNext: ShelfPlayback.UpNextShown) -> some View {
            if let card = upNext.card {
                NextEpisode.Card(content: card) {
                    NextEpisode.Cancel { playback.cancelUpNext() }
                    NextEpisode.PlayNow(title: upNext.primary) { playback.playNext() }
                }
            } else if upNext.isButton {
                NextEpisode.Button { playback.playNext() }
            }
        }

        /// The Playback menu's first items on iPad and Mac: Space, Left and
        /// Right by 10 seconds, and Rewind and Fast Forward on Shift-Left and
        /// Shift-Right, off while the track list is open
        /// (keyboard-commands/menu-items-follow-the-screen-in-front,
        /// keyboard-commands/fast-forward-and-rewind-from-the-keyboard).
        private func menuCommands(pickerOpen: Bool) -> PlaybackCommands {
            PlaybackCommands(
                playPause: MenuCommand(title: KeyCommand.pauseTitle(paused: transport.isPaused), isEnabled: !pickerOpen) {
                    transport.playPause()
                },
                skipBack: MenuCommand(title: KeyCommand.skipTitle(forward: false, seconds: 10), isEnabled: !pickerOpen) {
                    transport.skip(forward: false)
                },
                skipForward: MenuCommand(title: KeyCommand.skipTitle(forward: true, seconds: 10), isEnabled: !pickerOpen) {
                    transport.skip(forward: true)
                },
                rewind: MenuCommand(title: KeyCommand.rewind.title, isEnabled: !pickerOpen) {
                    transport.beginScan(forward: false)
                },
                fastForward: MenuCommand(title: KeyCommand.fastForward.title, isEnabled: !pickerOpen) {
                    transport.beginScan(forward: true)
                })
        }

        /// Left and right skip, Space plays and pauses, Escape closes. In a
        /// right-to-left language the arrows swap with the mirrored bar:
        /// Right goes back, Left forward. They
        /// work while the controls are hidden. Shift-Left and Shift-Right
        /// rewind and fast-forward, swapped the same way. While the Up next
        /// card shows, Escape is the card's Cancel instead; during a scan it
        /// goes back to where the scan began. Where the menus have the
        /// others, only Escape is here.
        private func keys(pickerOpen: Bool, cardShows: Bool) -> some View {
            ZStack {
                if !inMenus {
                    Group {
                        Button("Back 10 seconds") { transport.skip(forward: false) }
                            .keyboardShortcut(direction.leadingArrow, modifiers: [])
                        Button("Forward 10 seconds") { transport.skip(forward: true) }
                            .keyboardShortcut(direction.trailingArrow, modifiers: [])
                        Button("Play or pause") { transport.playPause() }
                            .keyboardShortcut(.space, modifiers: [])
                        Button(KeyCommand.rewind.title) { transport.beginScan(forward: false) }
                            .keyboardShortcut(direction.leadingArrow, modifiers: .shift)
                        Button(KeyCommand.fastForward.title) { transport.beginScan(forward: true) }
                            .keyboardShortcut(direction.trailingArrow, modifiers: .shift)
                    }
                    .disabled(pickerOpen)
                }
                if !cardShows {
                    Button("Close") {
                        if transport.isScanning { return transport.cancelScan() }
                        Task { await playback.close() }
                    }
                    .keyboardShortcut(.cancelAction)
                }
            }
            .frame(width: 0, height: 0)
            .opacity(0)
            .accessibilityHidden(true)
        }
    }
#endif
