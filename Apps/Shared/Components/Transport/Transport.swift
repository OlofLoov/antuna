import AntennaCore
import SwiftUI

/// The pieces that show and move the time of a movie or episode
/// (player-controls-and-playback-errors/move-around-in-a-movie-or-episode,
/// player-controls-and-playback-errors/fast-forward-and-rewind-in-a-movie-or-episode;
/// `TV-Title-Player-Transport`, `TV-Title-Player-Scrub`, `TV-Title-Player-Scan`,
/// `iPhone-Title-Player-Transport`, `iPhone-Title-Player-Scan`,
/// `iPad-Title-Player-Transport`). They take values and closures only.
enum Transport {
    /// The times the controls show, worked out by the screen.
    struct Times: Equatable {
        /// "12:04", on the left of the bar.
        let elapsed: String
        /// "-1:17:56", nil when the length is not known.
        let remaining: String?
        /// How far in, 0 to 1; nil leaves out the bar.
        let fraction: Double?
        /// "12 minutes, 4 seconds of 1 hour, 30 minutes", for VoiceOver.
        let spoken: String
    }

    /// A fast-forward or rewind as the badge shows it, worked out by the screen.
    struct Scan: Equatable {
        /// Picks the glyph: fast-forward when true, rewind when false.
        let forward: Bool
        /// "2×", "3×" or "4×".
        let badge: String
        /// "Fast-forwarding at 2 times speed", for VoiceOver.
        let spoken: String
    }

    /// The speed and direction of a scan in a white capsule, as the scrub
    /// target's time on Apple TV. The glyph never flips in a right-to-left
    /// language (design-system/playback-glyphs-keep-their-meaning).
    struct ScanBadge: View {
        let scan: Scan

        var body: some View {
            HStack(spacing: ScanBadge.spacing) {
                Image(systemName: scan.forward ? "forward.fill" : "backward.fill")
                    .environment(\.layoutDirection, .leftToRight)
                Text(scan.badge)
                    .monospacedDigit()
            }
            .font(.headline)
            .foregroundStyle(Palette.ground)
            .padding(ScanBadge.insets)
            .background(Palette.text, in: Capsule())
            .fixedSize()
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(scan.spoken)
            .accessibilityIdentifier("title.transport.scan")
        }
    }

    /// A line over the picture for a few seconds, read aloud by VoiceOver.
    struct Notice: View {
        let text: String

        var body: some View {
            Text(text)
                .font(.headline)
                .foregroundStyle(Palette.text)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(Palette.scrimTint.opacity(0.88), in: Capsule())
                .accessibilityIdentifier("title.transport.notice")
                .task(id: text) {
                    AccessibilityNotification.Announcement(text).post()
                }
        }
    }
}

#if os(tvOS)
    extension Transport {
        /// The Apple TV bar along the bottom of the picture: the title, the
        /// played part in the accent with the knob, the elapsed time under
        /// its left end and the remaining time under its right. While a
        /// slide moves a target, a second knob and its time show above the
        /// bar. While a scan runs, its badge takes the play glyph's place.
        /// The bar itself never takes focus; the accessory at the end
        /// of the title row, the Audio and Subtitles button, can.
        struct Bar<Accessory: View>: View {
            let title: String
            let times: Times
            let isPaused: Bool
            /// Where a slide points, 0 to 1, and its time; nil when none.
            var target: (fraction: Double, time: String)?
            /// The fast-forward or rewind running, nil when none.
            var scan: Scan?
            @ViewBuilder var accessory: Accessory

            init(
                title: String, times: Times, isPaused: Bool, target: (fraction: Double, time: String)? = nil, scan: Scan? = nil,
                @ViewBuilder accessory: () -> Accessory = { EmptyView() }
            ) {
                self.title = title
                self.times = times
                self.isPaused = isPaused
                self.target = target
                self.scan = scan
                self.accessory = accessory()
            }

            var body: some View {
                VStack(alignment: .leading, spacing: 18) {
                    HStack(spacing: 16) {
                        if let scan {
                            ScanBadge(scan: scan)
                        } else {
                            Image(systemName: isPaused ? "pause.fill" : "play.fill")
                                .font(.headline)
                                .foregroundStyle(Palette.textMuted)
                                .accessibilityLabel(isPaused ? "Paused" : "Playing")
                                .accessibilityIdentifier("title.transport.stateGlyph")
                        }
                        Text(title)
                            .font(.headline)
                            .lineLimit(1)
                        Spacer(minLength: 24)
                        accessory
                    }
                    if let fraction = times.fraction {
                        Track(fraction: fraction, target: target)
                    }
                    HStack {
                        Text(times.elapsed)
                            .accessibilityIdentifier("title.transport.elapsed")
                        Spacer()
                        if let remaining = times.remaining {
                            Text(remaining)
                                .accessibilityIdentifier("title.transport.remaining")
                        }
                    }
                    .font(.callout.monospacedDigit())
                    .foregroundStyle(Palette.textMuted)
                }
                .foregroundStyle(Palette.text)
                .padding(.horizontal, 90)
                .padding(.top, 120)
                .padding(.bottom, 60)
                .background {
                    LinearGradient(colors: [.clear, Palette.scrimTint.opacity(0.85)], startPoint: .top, endPoint: .bottom)
                }
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("title.transport")
            }
        }

        /// The bar's line: played in the accent up to the knob, and the
        /// target's knob with its time above while a slide moves it.
        struct Track: View {
            @Environment(\.accent) private var accent
            let fraction: Double
            var target: (fraction: Double, time: String)?

            var body: some View {
                GeometryReader { proxy in
                    let width = proxy.size.width
                    ZStack(alignment: .leading) {
                        Capsule().fill(Palette.surface(0.25)).frame(height: 10)
                        Capsule().fill(accent.color).frame(width: width * clamp(fraction), height: 10)
                        Circle().fill(Palette.text)
                            .frame(width: 24, height: 24)
                            .offset(x: width * clamp(fraction) - 12)
                        if let target {
                            let at = width * clamp(target.fraction)
                            Capsule().fill(Palette.text)
                                .frame(width: 6, height: 40)
                                .offset(x: at - 3)
                            Text(target.time)
                                .font(.headline.monospacedDigit())
                                .foregroundStyle(Palette.ground)
                                .padding(.horizontal, 18)
                                .padding(.vertical, 8)
                                .background(Palette.text, in: Capsule())
                                .fixedSize()
                                .alignmentGuide(.leading) { $0.width / 2 - at }
                                .offset(y: -64)
                                .accessibilityIdentifier("title.transport.target")
                        }
                    }
                    .frame(maxHeight: .infinity)
                }
                .frame(height: 40)
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("title.transport.track")
            }

            private func clamp(_ value: Double) -> Double {
                min(1, max(0, value))
            }
        }
    }

    extension Transport.ScanBadge {
        static let spacing: CGFloat = 10
        static let insets = EdgeInsets(top: 8, leading: 18, bottom: 8, trailing: 18)
    }

    private let previewTimes = Transport.Times(
        elapsed: "12:04", remaining: "-1:17:56", fraction: 724.0 / 5400, spoken: "12 minutes, 4 seconds of 1 hour, 30 minutes")

    #Preview("Transport bar, Apple TV, fast-forwarding", traits: .fixedLayout(width: 1920, height: 360)) {
        Transport.Bar(
            title: "The Long Way Home",
            times: Transport.Times(elapsed: "22:08", remaining: "-1:07:52", fraction: 1328.0 / 5400, spoken: ""),
            isPaused: true, scan: Transport.Scan(forward: true, badge: "2×", spoken: "Fast-forwarding at 2 times speed")
        ) {
            Transport.TracksButton(subtitlesOn: false, isAvailable: true, reachable: true) {}
        }
        .frame(maxHeight: .infinity, alignment: .bottom)
        .background(Color(white: 0.2))
    }

    #Preview("Transport bar, Apple TV, playing", traits: .fixedLayout(width: 1920, height: 360)) {
        Transport.Bar(title: "The Long Way Home", times: previewTimes, isPaused: false)
            .frame(maxHeight: .infinity, alignment: .bottom)
            .background(Color(white: 0.2))
    }

    #Preview("Transport bar, Apple TV, Audio and Subtitles button", traits: .fixedLayout(width: 1920, height: 360)) {
        Transport.Bar(title: "The Long Way Home", times: previewTimes, isPaused: false) {
            HStack(spacing: 24) {
                Transport.TracksButton(subtitlesOn: false, isAvailable: true, reachable: true) {}
                Transport.TracksButton(subtitlesOn: true, isAvailable: true, reachable: true) {}
                Transport.TracksButton(subtitlesOn: false, isAvailable: false, reachable: true) {}
            }
        }
        .frame(maxHeight: .infinity, alignment: .bottom)
        .background(Color(white: 0.2))
    }

    #Preview("Transport bar, Apple TV, sliding while paused", traits: .fixedLayout(width: 1920, height: 360)) {
        Transport.Bar(title: "The Long Way Home", times: previewTimes, isPaused: true, target: (0.42, "37:48"))
            .frame(maxHeight: .infinity, alignment: .bottom)
            .background(Color(white: 0.2))
    }
#else
    extension Transport {
        /// The iPhone, iPad and Mac controls over the middle and bottom of
        /// the picture: back 10, play or pause and forward 10 in the middle,
        /// and the scrubber between the elapsed and the remaining time at
        /// the bottom. The scrubber follows a finger or the pointer from
        /// anywhere on its 44 pt height and seeks once on release, as Live's
        /// timeshift scrubber does; VoiceOver swipes on it skip 10 seconds.
        /// Holding back 10 or forward 10 starts a scan, whose badge shows
        /// above the middle row while it runs.
        struct Controls: View {
            @Environment(\.accent) private var accent
            let times: Times
            let isPaused: Bool
            /// The fast-forward or rewind running, nil when none.
            var scan: Scan?
            let playPause: () -> Void
            let skip: (_ forward: Bool) -> Void
            /// A hold on back 10 or forward 10, or its VoiceOver action.
            var beginScan: (_ forward: Bool) -> Void = { _ in }
            let drag: (_ fraction: Double) -> Void
            let endDrag: () -> Void
            @Environment(\.layoutDirection) private var direction
            @Environment(\.locale) private var locale

            var body: some View {
                VStack {
                    Spacer()
                    GlassEffectContainer {
                        HStack(spacing: 36) {
                            skipButton(forward: false)
                            round(
                                isPaused ? "play.fill" : "pause.fill", label: isPaused ? "Play" : "Pause", id: "title.transport.playPause",
                                font: .largeTitle, action: playPause)
                            skipButton(forward: true)
                        }
                    }
                    .fixedSize()
                    .overlay(alignment: .top) {
                        if let scan {
                            ScanBadge(scan: scan)
                                .alignmentGuide(.top) { $0[.bottom] + 16 }
                        }
                    }
                    Spacer()
                    HStack(spacing: 12) {
                        Text(times.elapsed)
                            .accessibilityIdentifier("title.transport.elapsed")
                        if let fraction = times.fraction {
                            scrubber(fraction)
                        } else {
                            Spacer()
                        }
                        if let remaining = times.remaining {
                            Text(remaining)
                                .accessibilityIdentifier("title.transport.remaining")
                        }
                    }
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(Palette.text)
                    .padding(.horizontal, 20)
                    .padding(.bottom, 12)
                }
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("title.transport")
            }

            private func scrubber(_ fraction: Double) -> some View {
                GeometryReader { proxy in
                    let width = max(1, proxy.size.width)
                    let at = width * min(1, max(0, fraction))
                    ZStack(alignment: .leading) {
                        Capsule().fill(Palette.surface(0.3)).frame(height: 4)
                        Capsule().fill(accent.color).frame(width: at, height: 4)
                        Circle().fill(Palette.text)
                            .shadow(color: .black.opacity(0.35), radius: 3, y: 2)
                            .frame(width: 18, height: 18)
                            .offset(x: at - 9)
                    }
                    .frame(maxHeight: .infinity)
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { drag(direction.fromLeading($0.location.x, in: width) / width) }
                            .onEnded { _ in endDrag() })
                }
                .frame(height: 44)
                .accessibilityElement()
                .accessibilityLabel("Position")
                .accessibilityValue(times.spoken)
                .accessibilityAdjustableAction { direction in
                    switch direction {
                    case .increment: skip(true)
                    case .decrement: skip(false)
                    @unknown default: break
                    }
                }
                .accessibilityIdentifier("title.transport.scrubber")
            }

            /// Back 10 or forward 10: a click skips, or steps a running scan; a
            /// hold starts a scan. VoiceOver names both scans as actions.
            private func skipButton(forward: Bool) -> some View {
                HoldButton(click: { skip(forward) }, hold: { beginScan(forward) }) {
                    Image(systemName: forward ? "goforward.10" : "gobackward.10")
                        .font(.title2)
                        .foregroundStyle(Palette.text)
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.glass)
                .buttonBorderShape(.circle)
                .accessibilityLabel(forward ? "Forward 10 seconds" : "Back 10 seconds")
                .accessibilityIdentifier(forward ? "title.transport.skipForward" : "title.transport.skipBack")
                .accessibilityAction(named: Text(KeyCommand.rewind.title(locale))) { beginScan(false) }
                .accessibilityAction(named: Text(KeyCommand.fastForward.title(locale))) { beginScan(true) }
            }

            private func round(
                _ symbol: String, label: LocalizedStringResource, id: String, font: Font, action: @escaping () -> Void
            ) -> some View {
                Button(action: action) {
                    Image(systemName: symbol)
                        .font(font)
                        .foregroundStyle(Palette.text)
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.glass)
                .buttonBorderShape(.circle)
                .accessibilityLabel(label)
                .accessibilityIdentifier(id)
            }
        }
    }

    extension Transport.ScanBadge {
        static let spacing: CGFloat = 6
        static let insets = EdgeInsets(top: 6, leading: 14, bottom: 6, trailing: 14)
    }

    private let previewTimes = Transport.Times(
        elapsed: "12:04", remaining: "-1:17:56", fraction: 724.0 / 5400, spoken: "12 minutes, 4 seconds of 1 hour, 30 minutes")

    #Preview("Transport controls, iPhone, rewinding", traits: .fixedLayout(width: 390, height: 844)) {
        Transport.Controls(
            times: .init(elapsed: "8:31", remaining: "-1:21:29", fraction: 511.0 / 5400, spoken: ""), isPaused: true,
            scan: Transport.Scan(forward: false, badge: "3×", spoken: "Rewinding at 3 times speed"), playPause: {}, skip: { _ in },
            drag: { _ in }, endDrag: {}
        )
        .background(Color(white: 0.2))
    }

    #Preview("Transport controls, iPhone, playing", traits: .fixedLayout(width: 390, height: 844)) {
        Transport.Controls(times: previewTimes, isPaused: false, playPause: {}, skip: { _ in }, drag: { _ in }, endDrag: {})
            .background(Color(white: 0.2))
    }

    #Preview("Transport controls, iPad, paused", traits: .fixedLayout(width: 1180, height: 820)) {
        Transport.Controls(times: previewTimes, isPaused: true, playPause: {}, skip: { _ in }, drag: { _ in }, endDrag: {})
            .background(Color(white: 0.2))
    }

    #Preview("Transport controls, no length yet", traits: .fixedLayout(width: 390, height: 300)) {
        Transport.Controls(
            times: .init(elapsed: "0:42", remaining: nil, fraction: nil, spoken: "42 seconds"), isPaused: false, playPause: {},
            skip: { _ in }, drag: { _ in }, endDrag: {}
        )
        .background(Color(white: 0.2))
    }
#endif

#Preview("Transport notice", traits: .fixedLayout(width: 500, height: 80)) {
    Transport.Notice(text: "This stream can't skip")
        .padding()
        .background(Palette.ground)
}
