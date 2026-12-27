import AntennaCore
import Foundation
import Testing

@testable import Antenna

/// The channel tuned at launch failing before it played on iPhone, iPad
/// and Mac, with sources held by hand.
extension LiveLaunchChannelTests {
    // MARK: session-restore-and-recently-watched/a-channel-that-fails-at-launch-gives-way-to-the-list

    /// Launches with Film saved and Cabin held, the engine followed, and
    /// Film's first load failing with `failure`.
    fileprivate func launchFailing(_ failure: PlaybackFailure, _ sources: Sources, engine: PlayerTestEngine) async -> LiveModel {
        engine.failNextLoad = failure
        saveFilm()
        sources.playlists = [home.id: [news()]]
        sources.held = [cabin.id]
        let live = model(sources, engine: engine)
        Task { await live.observeEngine() }
        live.appeared()
        live.screenRestored(onLive: true)
        live.sceneBecameActive()
        live.sourcesChanged([home, cabin])
        await wait({ live.player.failure != nil }, "the launch channel fails")
        return live
    }

    @Test(
        "session-restore-and-recently-watched/a-channel-that-fails-at-launch-gives-way-to-the-list the banner replaces the error"
    )
    func quietAtLaunch() async {
        let live = await launchFailing(.notFound, Sources(), engine: PlayerTestEngine())
        #expect(live.player.launchQuiet)
        #expect(live.launchBannerShows)
        #expect(live.playing?.id == "film", "the failed channel stays the one playing and highlighted")
        #expect(live.player.message != nil, "the error is ready for when it shows")
    }

    @Test(
        "session-restore-and-recently-watched/a-channel-that-fails-at-launch-gives-way-to-the-list a touch shows the error"
    )
    func touchShowsTheError() async {
        let live = await launchFailing(.timedOut, Sources(), engine: PlayerTestEngine())
        live.player.endLaunchQuiet()
        #expect(!live.player.launchQuiet)
        #expect(!live.launchBannerShows)
        #expect(live.player.failure == .timedOut)
    }

    @Test(
        "session-restore-and-recently-watched/a-channel-that-fails-at-launch-gives-way-to-the-list Try again shows the spinner"
    )
    func tryAgain() async {
        let engine = PlayerTestEngine()
        let live = await launchFailing(.notFound, Sources(), engine: engine)
        engine.failNextLoad = .notFound
        live.player.retry()
        #expect(live.player.waiting == .spinner)
        #expect(!live.launchBannerShows)
        await wait({ live.player.failure != nil && engine.loaded.count == 2 }, "the second load fails")
        #expect(!live.player.launchQuiet, "the error shows")
    }

    @Test(
        "session-restore-and-recently-watched/a-channel-that-fails-at-launch-gives-way-to-the-list offline and login show the error",
        arguments: [PlaybackFailure.offline, .notAllowed])
    func notAboutTheChannel(failure: PlaybackFailure) async {
        let live = await launchFailing(failure, Sources(), engine: PlayerTestEngine())
        #expect(!live.player.launchQuiet)
        #expect(!live.launchBannerShows)
    }

    @Test("session-restore-and-recently-watched/a-channel-that-fails-at-launch-gives-way-to-the-list played, then dropped")
    func playedThenDropped() async {
        let engine = PlayerTestEngine()
        let live = await launch(Sources(), engine: engine)
        Task { await live.observeEngine() }
        await wait({ live.playback == .playing })
        engine.send(.failed(.stoppedSendingData))
        await wait({ live.player.failure != nil })
        #expect(!live.player.launchQuiet)
    }

    @Test("session-restore-and-recently-watched/a-channel-that-fails-at-launch-gives-way-to-the-list after a pick")
    func afterAPick() async {
        let engine = PlayerTestEngine()
        let sources = Sources()
        let live = await launchFailing(.notFound, sources, engine: engine)
        await live.settled(waitingOn: home.id)
        engine.failNextLoad = .notFound
        live.pick(live.channels[0])
        #expect(!live.player.launchQuiet, "a pick ends the quiet")
        await wait({ live.player.failure != nil && engine.loaded.count == 2 })
        #expect(!live.player.launchQuiet)
    }

    @Test(
        "session-restore-and-recently-watched/a-channel-that-fails-at-launch-gives-way-to-the-list from a loaded list"
    )
    func fromTheList() async {
        store.write(LastChannelKey(sourceID: home.id, channelID: "news"))
        let engine = PlayerTestEngine()
        engine.failNextLoad = .serverError
        let sources = Sources()
        sources.playlists = [home.id: [news()]]
        let live = model(sources, engine: engine)
        live.appeared()
        live.sourcesChanged([home])
        await wait({ live.player.failure != nil })
        #expect(live.playing?.id == "news")
        #expect(live.player.launchQuiet)
    }

    @Test("session-restore-and-recently-watched/the-fresh-list-decides a quiet failure tunes again quietly")
    func quietRetune() async {
        let engine = PlayerTestEngine()
        let sources = Sources()
        let live = await launchFailing(.notFound, sources, engine: engine)
        engine.failNextLoad = .notFound
        sources.playlists[cabin.id] = [film()]
        sources.release(cabin.id)
        await wait({ engine.loaded.count == 2 && live.player.failure != nil }, "tuned again and failed again")
        #expect(live.player.launchQuiet, "still the launch's attempt")
        #expect(live.launchBannerShows)
    }

    @Test("session-restore-and-recently-watched/the-fresh-list-decides the re-tune plays and the banner goes")
    func quietRetunePlays() async {
        let engine = PlayerTestEngine()
        let sources = Sources()
        let live = await launchFailing(.notFound, sources, engine: engine)
        sources.playlists[cabin.id] = [film()]
        sources.release(cabin.id)
        await wait({ live.playback == .playing }, "the list's link plays")
        #expect(!live.player.atLaunch)
        #expect(!live.launchBannerShows)
    }

    @Test("live-tv-on-iphone-ipad-mac/sideways-on-iphone-fills-the-screen a launch channel that failed keeps the list until it plays")
    func sidewaysWaits() {
        let channel = film()
        let launching = SidewaysLive(sideways: true, channel: channel)
        let quiet = SidewaysLive(sideways: true, channel: channel, launchQuiet: true)
        #expect(SidewaysLive.fullScreen(from: launching, to: quiet) == false, "full screen ends")
        #expect(SidewaysLive.fullScreen(from: quiet, to: launching) == true, "playing fills the screen again")
        #expect(SidewaysLive.fullScreen(from: launching, to: launching) == true)
    }
}
