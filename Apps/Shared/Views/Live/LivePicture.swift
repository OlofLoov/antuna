#if os(iOS) || os(macOS)
    import AntennaCore
    import SwiftUI

    extension EnvironmentValues {
        /// Opens the groups from the player's error, on the open group
        /// (player-controls-and-playback-errors/go-to-another-group-from-the-error).
        /// Nil where the groups are already on screen beside the error.
        @Entry var openChannelGroups: OpenChannelGroupsAction?
    }

    /// What `openChannelGroups` calls. A struct rather than a bare closure,
    /// which SwiftUI flags in an `@Entry`.
    struct OpenChannelGroupsAction {
        let perform: @MainActor () -> Void

        @MainActor func callAsFunction() { perform() }
    }

    /// The picture area, 16:9: the playing channel with its controls, or
    /// "Select a channel" before one is picked. The same engine feeds it in
    /// every layout, so moving it never restarts the channel.
    struct LivePicture: View {
        @Environment(\.locale) private var locale
        @Environment(\.layoutDirection) private var direction
        @Environment(LiveModel.self) private var live
        @Environment(\.openChannelGroups) private var openChannelGroups
        /// Which half of the picture a double-tap lands on.
        @State private var surfaceWidth: CGFloat = 0
        #if os(iOS)
            @Environment(\.horizontalSizeClass) private var sizeClass
        #endif

        var body: some View {
            Color.clear
                .aspectRatio(16 / 9, contentMode: .fit)
                .overlay {
                    if live.playing != nil {
                        PlayerSurfaceView(engine: live.engine)
                            .overlay { PlayerSubtitles(engine: live.engine, raised: live.controlsShown ? 52 : 0) }
                            .contentShape(Rectangle())
                            .onGeometryChange(for: CGFloat.self) {
                                $0.size.width
                            } action: {
                                surfaceWidth = $0
                            }
                            .onTapGesture(count: 2) { location in
                                live.player.timeshift.doubleTapSkip(forward: direction.isTrailing(right: location.x > surfaceWidth / 2))
                            }
                            .onTapGesture { live.controlsShown ? live.hideControls() : live.showControls(after: .touch) }
                            .gesture(swipe)
                            .onContinuousHover { phase in
                                switch phase {
                                case .active: live.showControls(after: .pointerInside)
                                case .ended: live.showControls(after: .pointerLeft)
                                }
                            }
                            .accessibilityElement()
                            .accessibilityLabel("Picture")
                            .accessibilityHint("Shows the player controls")
                            .accessibilityAddTraits(.isButton)
                            .accessibilityAction { live.showControls(after: .touch) }
                            .accessibilityActions(live.pictureActions)
                            .accessibilityIdentifier("browse.player.surface")
                        if live.player.airPlayActive {
                            PlayerStatus.Elsewhere(text: "Playing on AirPlay", systemImage: "airplayvideo")
                        } else if live.player.pictureInPictureActive {
                            PlayerStatus.Elsewhere(text: "Playing in Picture in Picture", systemImage: "pip")
                        }
                        PlayerWaitingLayer(player: live.player)
                        if let notice = live.player.timeshift.notice {
                            Timeshift.Notice(text: notice)
                                .frame(maxHeight: .infinity, alignment: .top)
                                .padding(.top, 12)
                        }
                        if live.player.launchQuiet, !live.fullScreen, let channel = live.playing {
                            notResponding(channel)
                        } else if let message = live.player.message {
                            failure(message)
                        }
                    } else if live.status.isMessage {
                        // The list's message is the one state on screen
                        // (design-system/empty-and-error-states-share-one-layout).
                        Palette.ground
                    } else {
                        Browse.NothingSelected()
                    }
                }
                .overlay(alignment: .top) {
                    // The line under the picture names the channel outside full screen.
                    if live.fullScreen, live.controlsShown, let channel = live.playing, live.player.failure == nil {
                        title(channel)
                            .transition(.opacity)
                    }
                }
                .overlay(alignment: .topTrailing) {
                    // Picture in Picture and AirPlay sit at the top, as in the system player.
                    if live.controlsShown, live.playing != nil, live.player.failure == nil {
                        topControls
                            .transition(.opacity)
                    }
                }
                .overlay(alignment: .bottom) {
                    if live.controlsShown, live.playing != nil, live.player.failure == nil {
                        controls
                            .transition(.opacity)
                    }
                }
                // Connected to an Apple TV, the area shows what the TV plays in
                // place of video (play-on-apple-tv/the-phone-opens-no-stream-while-connected).
                .overlay { PlayOnConnectedPicture() }
                .clipped()
                .background { LiveSkipKeys(live: live) }
                .animation(.easeOut(duration: 0.2), value: live.controlsShown)
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("browse.player")
        }

        /// A mostly vertical swipe of 60 pt or more changes channel, up for
        /// the next one (live-tv-on-iphone-ipad-mac/swipe-on-the-picture-to-change-channel).
        private var swipe: some Gesture {
            DragGesture(minimumDistance: 24).onEnded { value in
                let rise = value.translation.height
                guard abs(rise) >= 60, abs(rise) > abs(value.translation.width) else { return }
                live.zap(by: rise < 0 ? 1 : -1)
            }
        }

        /// The channel and its programme over the top of the full-screen
        /// picture, with the controls
        /// (live-tv-on-iphone-ipad-mac/the-full-screen-channel-line-fades-with-the-controls).
        private func title(_ channel: Channel) -> some View {
            TimelineView(.periodic(from: .now, by: LiveClock.tick)) { context in
                let text = live.nowText(for: channel, at: context.date, locale: locale)
                Browse.PictureTitle(title: text.title, detail: text.compact) {
                    Browse.Logo(url: channel.logoURL, initials: Channel.initials(for: channel.name), isSelected: true)
                }
            }
        }

        /// The launch channel failed before it played: its logo and name at
        /// rest while the banner above the list says so. A tap shows the
        /// error (session-restore-and-recently-watched/a-channel-that-fails-at-launch-gives-way-to-the-list).
        /// Full screen hides the banner, so there the error shows at once.
        private func notResponding(_ channel: Channel) -> some View {
            Browse.NotRespondingPicture(name: channel.name) {
                Browse.Logo(url: channel.logoURL, initials: Channel.initials(for: channel.name), isSelected: true)
            }
            .contentShape(Rectangle())
            .onTapGesture { live.player.endLaunchQuiet() }
            .accessibilityAddTraits(.isButton)
            .accessibilityHint("Shows the error")
            .accessibilityAction { live.player.endLaunchQuiet() }
        }

        /// The error in place of the picture with Try again, and Channels
        /// where the screen offers it
        /// (player-controls-and-playback-errors/go-to-another-group-from-the-error).
        /// In full screen only the exit button stays, and the error names the channel.
        private func failure(_ message: FailureMessage) -> some View {
            PlayerStatus.Failure(
                channel: live.fullScreen ? live.playing.map { live.subject(for: $0).line } : nil, title: message.title,
                explanation: message.explanation
            ) {
                Button(PlayerStatusText.tryAgain(locale)) { live.player.retry() }
                    .accessibilityIdentifier("player.retry")
                if let openChannelGroups {
                    Button(PlayerStatusText.channels(locale)) { openChannelGroups() }
                        .accessibilityIdentifier("player.channels")
                }
            }
            .overlay(alignment: .topTrailing) {
                if live.fullScreen {
                    Browse.ExitFullScreenButton { live.setFullScreen(false) }
                        .padding(8)
                }
            }
        }

        /// The audio-and-subtitles button and its menu
        /// (player-controls-and-playback-errors/one-button-for-audio-and-subtitles).
        private var tracksButton: some View {
            let player = live.player
            return TrackPicker.MenuButton(
                audio: player.audioRows, subtitles: player.subtitleRows,
                footer: [.verbatim(player.streamLine)],
                subtitlesOn: player.subtitlesOn, isAvailable: player.hasTrackChoices,
                pickAudio: { player.selectAudio($0) }, pickSubtitle: { player.selectSubtitle($0) },
                shown: { $0 ? player.openPicker() : player.closePicker() })
        }

        /// True at compact width on iPhone and iPad, never on a Mac.
        private var isCompact: Bool {
            #if os(iOS)
                sizeClass == .compact
            #else
                false
            #endif
        }

        /// Antuna reads this stream itself, so it cannot go to AirPlay. The
        /// movie player's menu says so; on Live the AirPlay button says it on press.
        static let noAirPlay: LocalizedStringResource = "AirPlay not available for this stream"

        /// True where the AirPlay list routes one player rather than the
        /// app's sound, so an HLS link is prepared for it as it opens.
        private static var airPlayListRoutesOnePlayer: Bool {
            #if os(macOS)
                true
            #else
                false
            #endif
        }

        /// The AirPlay button, on every live channel
        /// (player-controls-and-playback-errors/extra-buttons-on-iphone-ipad-and-mac).
        /// It opens the list where the channel can go to AirPlay and says
        /// why not where it cannot.
        @ViewBuilder private var airPlayButton: some View {
            let player = live.player
            if player.airPlayPossible {
                AirPlayPicker(
                    opened: { player.airPlayListOpened(preparesPlayer: Self.airPlayListRoutesOnePlayer) },
                    closed: { player.airPlayListClosed() },
                    attach: { picker in
                        #if os(macOS)
                            live.engine.attachAirPlayList(picker)
                        #endif
                    })
            } else {
                AirPlayRefusedButton { player.airPlayRefused() }
            }
        }

        @ViewBuilder private var controls: some View {
            if live.player.timeshift.canRewind {
                LiveTimeshiftStrip(extras: { extras })
            } else {
                strip
            }
        }

        private var strip: some View {
            TimelineView(.periodic(from: .now, by: LiveClock.tick)) { context in
                let progress = live.playing.map { live.nowText(for: $0, at: context.date, locale: locale) }?.progress
                Browse.Controls(
                    isPaused: live.isPaused, progress: progress, clock: LiveModel.time(context.date, locale: locale),
                    isFullScreen: live.fullScreen,
                    playPause: {
                        live.playPause()
                        live.showControls(after: .touch)
                    },
                    toggleFullScreen: {
                        live.setFullScreen(!live.fullScreen)
                        live.showControls(after: .touch)
                    }
                ) {
                    extras
                }
            }
        }

        /// The buttons each platform adds to the strip.
        @ViewBuilder private var extras: some View {
            // Outside full screen the now-playing line or the details panel has the star.
            if live.fullScreen, let channel = live.playing {
                LivePlayerFavoriteButton(channel: channel)
            }
            Browse.PreviousChannelButton(isAvailable: live.previousChannel != nil) {
                live.playPreviousChannel()
                live.showControls(after: .touch)
            }
            tracksButton
            #if os(macOS)
                PlayerVolumeControls.MuteButton(isMuted: live.player.muted, level: live.player.volume) {
                    live.player.toggleMute()
                }
                PlayerVolumeControls.Slider(level: live.player.muted ? 0 : live.player.volume) { live.player.setVolume($0) }
            #endif
        }

        /// AirPlay and Picture in Picture at the top trailing corner of the
        /// picture on a glass capsule, where the system player puts them, so
        /// the strip along the bottom keeps its width for the programme bar
        /// (design-system/liquid-glass-stays-on-the-navigation-layer).
        private var topControls: some View {
            HStack(spacing: 0) {
                // AirPlay at compact width is reached from full screen or Control Center.
                if live.fullScreen || !isCompact {
                    airPlayButton
                }
                Browse.PictureInPictureButton(isAvailable: live.canPictureInPicture) {
                    live.engine.startPictureInPicture()
                }
            }
            .foregroundStyle(Palette.text)
            .tint(Palette.text)
            .padding(.horizontal, 4)
            .glassEffect(.regular, in: Capsule())
            .padding(8)
        }
    }
#endif
