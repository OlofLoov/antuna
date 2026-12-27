import AntennaCore
import Foundation
import Testing

@testable import AntennaTV

/// The last channel started at launch on Apple TV from what was saved,
/// before its source's list loads, against a scripted loader.
@MainActor
@Suite(.timeLimit(.minutes(1))) struct ShellLaunchChannelTests {
    let engine = RecordingEngine()
    let loader = ScriptedLoader()
    let clock = ManualClock()
    let defaults: UserDefaults
    let launchDirectory = FileManager.default.temporaryDirectory.appending(path: "shell-launch-tests-\(UUID().uuidString)")
    let model: ShellModel
    let login = SavedChannel.Login(username: "alice", password: "s3cr3t-pass")

    let sourceA = SourceDescriptor(name: "A", kind: .m3u, url: URL(fileURLWithPath: "/a.m3u"))
    let sourceB = SourceDescriptor(
        name: "B", kind: .xtream, url: URL(string: "http://b.example") ?? URL(fileURLWithPath: "/"), credentialKey: "b")

    init() throws {
        defaults = try #require(UserDefaults(suiteName: "shell-launch-tests-\(UUID().uuidString)"))
        let loader = loader
        let clock = clock
        var dependencies = ShellModel.Dependencies(
            engine: engine,
            load: { try await loader.load($0) },
            hasLogin: { _ in true },
            recents: RecentsStore(defaults: defaults, launchDirectory: launchDirectory),
            sleep: { try await clock.sleep($0) },
            guide: nil)
        let sourceB = sourceB.id
        let login = login
        dependencies.launchLogins = { $0.id == sourceB ? [login] : [] }
        model = ShellModel(dependencies)
    }

    private var store: RecentsStore { RecentsStore(defaults: defaults, launchDirectory: launchDirectory) }

    private func wait(_ condition: () -> Bool, _ comment: Comment? = nil) async {
        for _ in 0..<5000 {
            if condition() { return }
            await Task.yield()
        }
        Issue.record(comment ?? "timed out")
    }

    private func settle() async {
        for _ in 0..<200 { await Task.yield() }
    }

    private func news(_ link: String = "http://b.example/live/alice/s3cr3t-pass/7.ts") -> Channel {
        Channel(
            id: "news", name: "News", streamURL: URL(string: link) ?? URL(fileURLWithPath: "/"), number: 7, hasCatchup: true,
            sourceID: sourceB.id)
    }

    /// News saved for launch on source B, then launch with both sources loading.
    private func launch() async {
        store.write(LastChannelKey(sourceID: sourceB.id, channelID: "news"))
        store.saveLaunch(news(), logins: [login])
        model.sourcesChanged([sourceA, sourceB])
        await wait({ loader.isWaiting(sourceA.id) && loader.isWaiting(sourceB.id) }, "both sources loading")
    }

    // MARK: session-restore-and-recently-watched/the-last-channel-starts-before-its-source-loads

    @Test("tvos-shell/back-to-the-last-channel-on-launch the saved channel plays before its source loads, past the 10 seconds")
    func startsBeforeTheList() async {
        await launch()
        await wait({ engine.plays > 0 }, "the saved channel plays")
        #expect(engine.loaded == [news().streamURL])
        #expect(model.tuned?.id == "news")
        clock.advance(by: .seconds(11))
        loader.finish(sourceA.id, with: [.fixture("a1")])
        await settle()
        #expect(engine.loaded.count == 1, "neither the deadline nor another source changes the channel")
    }

    @Test(
        "session-restore-and-recently-watched/the-last-channel-starts-before-its-source-loads a source whose channels are not saved waits"
    )
    func notSaved() async {
        store.write(LastChannelKey(sourceID: sourceB.id, channelID: "news"))
        model.sourcesChanged([sourceA, sourceB])
        await wait({ loader.isWaiting(sourceB.id) })
        await settle()
        #expect(engine.loaded.isEmpty)
        loader.finish(sourceB.id, with: [news()])
        await wait({ engine.plays > 0 })
        #expect(model.tuned?.id == "news")
    }

    // MARK: session-restore-and-recently-watched/the-fresh-list-decides

    @Test("session-restore-and-recently-watched/the-fresh-list-decides the same stream plays on with the list's details")
    func sameStream() async {
        await launch()
        await wait({ engine.plays > 0 })
        loader.finish(sourceB.id, with: [news()])
        await wait({ model.tuned?.hasCatchup == true }, "the list's channel takes over")
        #expect(engine.loaded.count == 1, "no reload")
    }

    @Test("session-restore-and-recently-watched/the-fresh-list-decides a changed link tunes again")
    func changedLink() async {
        await launch()
        await wait({ engine.plays > 0 })
        let moved = news("http://b2.example/live/alice/s3cr3t-pass/7.ts")
        loader.finish(sourceB.id, with: [moved])
        await wait({ engine.loaded.count == 2 })
        #expect(engine.loaded.last == moved.streamURL)
    }

    @Test("session-restore-and-recently-watched/the-fresh-list-decides on Apple TV a channel the list lacks gives way to the first channel")
    func gone() async {
        await launch()
        await wait({ engine.plays > 0 })
        loader.finish(sourceA.id, with: [.fixture("a1")])
        await settle()
        loader.finish(sourceB.id, with: [.fixture("b1")])
        await wait({ engine.loaded.last == Channel.fixture("a1").streamURL }, "the first source's first channel plays")
    }

    @Test("session-restore-and-recently-watched/the-fresh-list-decides a failed start tunes again from the list")
    func failedStart() async {
        engine.failLoads = true
        await launch()
        await wait({ model.player.failure != nil })
        engine.failLoads = false
        loader.finish(sourceB.id, with: [news()])
        await wait({ engine.loaded.count == 2 && engine.plays > 0 })
    }

    @Test("session-restore-and-recently-watched/the-fresh-list-decides a list that fails leaves the channel playing")
    func listFails() async {
        await launch()
        await wait({ engine.plays > 0 })
        loader.fail(sourceB.id, with: URLError(.notConnectedToInternet))
        await settle()
        #expect(model.tuned?.id == "news")
        #expect(engine.loaded.count == 1)
    }

    // MARK: session-restore-and-recently-watched/a-channel-that-fails-at-launch-gives-way-to-the-list

    /// News on source B tuned from its list at launch, failing, with both
    /// sources loaded and the catalogue listed.
    private func launchFailingFromTheList() async {
        engine.failLoads = true
        store.write(LastChannelKey(sourceID: sourceB.id, channelID: "news"))
        model.sourcesChanged([sourceA, sourceB])
        await wait({ loader.isWaiting(sourceA.id) && loader.isWaiting(sourceB.id) })
        loader.finish(sourceB.id, with: [news()])
        await wait({ model.player.failure != nil }, "the launch channel fails")
        loader.finish(sourceA.id, with: [.fixture("a1")])
        await wait({ model.sources.allSatisfy { $0.state != .loading } })
        model.listed = true
    }

    @Test(
        "session-restore-and-recently-watched/a-channel-that-fails-at-launch-gives-way-to-the-list the overlay opens on Apple TV"
    )
    func overlayOpens() async {
        await launchFailingFromTheList()
        #expect(model.player.launchQuiet)
        #expect(model.launchFailureWaits)
        #expect(model.showLaunchFailure())
        #expect(model.pickerOpen)
        #expect(model.tuned?.id == "news", "the failed channel stays tuned for the overlay to highlight")
        #expect(model.player.launchQuiet, "the overlay's line shows until the user acts")
    }

    @Test(
        "session-restore-and-recently-watched/a-channel-that-fails-at-launch-gives-way-to-the-list the failed channel takes the highlight"
    )
    func focusOnTheFailedChannel() async throws {
        await launchFailingFromTheList()
        #expect(model.showLaunchFailure())
        let catalogue = Catalogue<Int>(channels: model.channels, groupOrder: [:], favorites: [])
        let failed = try #require(model.tuned.flatMap(RowKey.init))
        #expect(ChannelOverlayModel().open(catalogue, playing: model.tuned) == .channel(failed), "the row, not the group column")
    }

    @Test(
        "session-restore-and-recently-watched/a-channel-that-fails-at-launch-gives-way-to-the-list the overlay waits for the list"
    )
    func waitsForTheChannels() async {
        engine.failLoads = true
        await launch()
        await wait({ model.player.failure != nil })
        #expect(model.player.launchQuiet)
        #expect(!model.launchFailureWaits, "sources still load")
    }

    @Test(
        "tv-channel-overlay/select-on-the-playing-channel-does-not-restart-it select on the channel that failed at launch loads it again"
    )
    func selectReloads() async {
        await launchFailingFromTheList()
        #expect(model.showLaunchFailure())
        let loads = engine.loaded.count
        await model.pickFromOverlay(news())
        await wait({ engine.loaded.count == loads + 1 }, "loaded again")
        #expect(!model.pickerOpen)
        await wait({ model.player.failure != nil }, "it fails again")
        #expect(!model.player.launchQuiet, "the error shows")
        #expect(model.liveFocus == .retry)
    }

    @Test("session-restore-and-recently-watched/a-channel-that-fails-at-launch-gives-way-to-the-list Menu shows the error")
    func menuShowsTheError() async {
        await launchFailingFromTheList()
        #expect(model.showLaunchFailure())
        #expect(model.closeOverlay(), "Menu ends the quiet")
        #expect(!model.pickerOpen)
        #expect(!model.player.launchQuiet)
        #expect(model.player.message != nil)
        #expect(model.liveFocus == .retry)
    }

    @Test("tv-channel-overlay/menu-closes-without-changing-anything Menu on an overlay the user opened leaves the error as it was")
    func menuOnTheUsersOverlay() async {
        await launch()
        await wait({ engine.plays > 0 })
        model.player.stateChanged(.playing)
        model.openPicker()
        #expect(!model.closeOverlay())
        #expect(!model.pickerOpen)
        #expect(model.liveFocus == .picture)
    }

    @Test(
        "session-restore-and-recently-watched/a-channel-that-fails-at-launch-gives-way-to-the-list the error behind other screens"
    )
    func notInFront() async {
        await launchFailingFromTheList()
        model.signInRequest = SignInRequest(id: sourceB.id, name: "B", credentialKey: "b")
        #expect(!model.showLaunchFailure())
        #expect(!model.pickerOpen)
        #expect(!model.player.launchQuiet)
    }

    @Test("tvos-shell/back-to-the-last-channel-on-launch the first channel after the 10 seconds gives way the same")
    func afterTheDeadline() async {
        engine.failLoads = true
        store.write(LastChannelKey(sourceID: sourceB.id, channelID: "news"))
        model.sourcesChanged([sourceA, sourceB])
        await wait({ loader.isWaiting(sourceA.id) && loader.isWaiting(sourceB.id) })
        loader.finish(sourceA.id, with: [.fixture("a1")])
        await settle()
        #expect(engine.loaded.isEmpty, "the last channel's source has 10 seconds")
        clock.advance(by: .seconds(11))
        await wait({ model.player.failure != nil }, "the first channel fails")
        #expect(model.tuned?.id == Channel.fixture("a1").id)
        #expect(model.player.launchQuiet)
    }

    @Test(
        "session-restore-and-recently-watched/a-channel-that-fails-at-launch-gives-way-to-the-list Apple TV offline and login",
        arguments: [PlaybackFailure.offline, .notAllowed])
    func notAboutTheChannel(failure: PlaybackFailure) async {
        engine.failure = failure
        await launchFailingFromTheList()
        #expect(!model.player.launchQuiet)
        #expect(!model.launchFailureWaits)
    }

    @Test("session-restore-and-recently-watched/a-channel-that-fails-at-launch-gives-way-to-the-list Apple TV played, then dropped")
    func playedThenDropped() async {
        await launch()
        await wait({ engine.plays > 0 })
        model.player.stateChanged(.playing)
        model.player.stateChanged(.failed(.stoppedSendingData))
        #expect(model.player.failure == .stoppedSendingData)
        #expect(!model.player.launchQuiet)
    }

    @Test("session-restore-and-recently-watched/a-channel-that-fails-at-launch-gives-way-to-the-list Apple TV after a pick")
    func afterAPick() async {
        await launch()
        await wait({ engine.plays > 0 })
        engine.failLoads = true
        loader.finish(sourceA.id, with: [.fixture("a1")])
        await settle()
        await model.pick(.fixture("a1"))
        await wait({ model.player.failure != nil })
        #expect(!model.player.launchQuiet)
    }

    @Test("session-restore-and-recently-watched/the-fresh-list-decides on Apple TV a quiet failure tunes again quietly, then plays")
    func quietRetune() async {
        engine.failLoads = true
        await launch()
        await wait({ model.player.failure != nil })
        #expect(model.player.launchQuiet)
        loader.finish(sourceB.id, with: [news()])
        await wait({ engine.loaded.count == 2 && model.player.failure != nil }, "tuned again from the list and failed again")
        #expect(model.player.launchQuiet, "still the launch's attempt")

        engine.failLoads = false
        model.player.retry()
        await wait({ engine.plays > 0 })
        model.player.stateChanged(.playing)
        #expect(!model.player.atLaunch)
        #expect(!model.player.launchQuiet)
    }

    // MARK: session-restore-and-recently-watched/what-is-saved-for-launch-holds-no-login

    @Test("session-restore-and-recently-watched/what-is-saved-for-launch-holds-no-login the file never holds the login")
    func fileHoldsNoLogin() async throws {
        model.sourcesChanged([sourceA, sourceB])
        await wait({ loader.isWaiting(sourceB.id) })
        loader.finish(sourceB.id, with: [news()])
        await wait({ engine.plays > 0 })
        await wait({ store.launch.read() != nil }, "saved after the stream loads")
        let text = String(decoding: try Data(contentsOf: store.launch.file), as: UTF8.self)
        #expect(text.contains("news"))
        #expect(!text.contains("alice") && !text.contains("s3cr3t"))
    }
}
