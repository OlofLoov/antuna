import Testing

@testable import AntennaTV

/// Where up and down go in the Apple TV movie player.
struct TitleRemoteMovesTests {
    @Test("player-controls-and-playback-errors/audio-and-subtitles-from-the-bar-on-apple-tv down reaches the bar's button and up goes back")
    func downAndUp() {
        #expect(TitleRemoteMoves.down(from: .picture, nextEpisode: false, hasChoices: true) == .tracks)
        #expect(TitleRemoteMoves.up(from: .tracks, nextEpisode: false) == .picture)
        #expect(TitleRemoteMoves.down(from: .tracks, nextEpisode: false, hasChoices: true) == nil)
        #expect(TitleRemoteMoves.up(from: .picture, nextEpisode: false) == nil)
    }

    @Test("player-controls-and-playback-errors/audio-and-subtitles-from-the-bar-on-apple-tv a grayed-out button never takes focus")
    func noChoices() {
        #expect(TitleRemoteMoves.down(from: .picture, nextEpisode: false, hasChoices: false) == nil)
        #expect(TitleRemoteMoves.down(from: .nextEpisode, nextEpisode: true, hasChoices: false) == nil)
    }

    @Test("up-next/up-next-on-the-siri-remote the Next episode button comes before the bar's button")
    func nextEpisodeFirst() {
        #expect(TitleRemoteMoves.down(from: .picture, nextEpisode: true, hasChoices: true) == .nextEpisode)
        #expect(TitleRemoteMoves.down(from: .nextEpisode, nextEpisode: true, hasChoices: true) == .tracks)
        #expect(TitleRemoteMoves.up(from: .tracks, nextEpisode: true) == .nextEpisode)
        #expect(TitleRemoteMoves.up(from: .nextEpisode, nextEpisode: true) == .picture)
    }

    @Test("up-next/up-next-on-the-siri-remote the Next episode button takes focus from the picture when it shows")
    func buttonTakesFocus() {
        #expect(TitleRemoteMoves.takesFocus(focus: .picture, buttonShows: true, declined: false, scrubbing: false))
        #expect(!TitleRemoteMoves.takesFocus(focus: .picture, buttonShows: false, declined: false, scrubbing: false))
        #expect(!TitleRemoteMoves.takesFocus(focus: .nextEpisode, buttonShows: true, declined: false, scrubbing: false))
    }

    @Test("up-next/up-next-on-the-siri-remote the button leaves focus on the bar, the panel and the picture after Back")
    func buttonLeavesFocusAlone() {
        #expect(!TitleRemoteMoves.takesFocus(focus: .tracks, buttonShows: true, declined: false, scrubbing: false))
        #expect(!TitleRemoteMoves.takesFocus(focus: .segment(.subtitles), buttonShows: true, declined: false, scrubbing: false))
        #expect(!TitleRemoteMoves.takesFocus(focus: nil, buttonShows: true, declined: false, scrubbing: false))
        #expect(!TitleRemoteMoves.takesFocus(focus: .picture, buttonShows: true, declined: true, scrubbing: false))
    }

    @Test("up-next/up-next-on-the-siri-remote select with a slide's target plays from the target")
    func slideTarget() {
        #expect(!TitleRemoteMoves.takesFocus(focus: .picture, buttonShows: true, declined: false, scrubbing: true))
        #expect(!TitleRemoteMoves.selectPlaysNext(scrubbing: true))
        #expect(TitleRemoteMoves.selectPlaysNext(scrubbing: false))
    }

    @Test("player-controls-and-playback-errors/audio-and-subtitles-from-the-bar-on-apple-tv the panel keeps its own moves")
    func panel() {
        #expect(TitleRemoteMoves.down(from: .segment(.audio), nextEpisode: false, hasChoices: true) == nil)
        #expect(TitleRemoteMoves.up(from: .track("off"), nextEpisode: false) == nil)
    }
}
