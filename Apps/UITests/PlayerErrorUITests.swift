import XCTest

/// The error in place of the in-place player on iPhone, with Try again
/// (player-controls-and-playback-errors capability), on the scripted launch
/// of `LiveUITests`. `UITESTING_PLAYBACK=fail-<reason>` fails the first
/// load of each channel.
@MainActor
final class PlayerErrorUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    override func tearDown() async throws {
        await MainActor.run { XCUIDevice.shared.orientation = .portrait }
    }

    private func launchFailing(_ reason: String, environment: [String: String] = [:]) throws -> XCUIApplication {
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .phone, "the narrow layout tests run on an iPhone")
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing-live", "channels"]
        app.launchEnvironment["UITESTING_PLAYBACK"] = "fail-\(reason)"
        app.launchEnvironment.merge(environment) { _, new in new }
        app.launchInEnglish()
        XCTAssertTrue(app.row(0).waitForExistence(timeout: 10), "the channel list never appeared")
        app.row(0).tap()
        XCTAssertTrue(app.element("player.error").waitForExistence(timeout: 10), "no error")
        return app
    }

    /// Plays the first channel and waits until it is stored, then opens
    /// the app again with that channel's first load failing for `reason`.
    /// The relaunch tunes it from the loaded list, not from what was saved
    /// for launch, so the list does not tune it again.
    private func relaunchFailing(_ reason: String, environment: [String: String] = [:]) throws -> XCUIApplication {
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .phone, "the narrow layout tests run on an iPhone")
        XCUIDevice.shared.orientation = .portrait
        let lastChannel = FileManager.default.temporaryDirectory.appending(path: "player-error-last-\(UUID().uuidString).txt")
        addTeardownBlock { try? FileManager.default.removeItem(at: lastChannel) }
        var app = XCUIApplication()
        app.launchArguments = ["-ui-testing-live", "channels"]
        app.launchEnvironment["UITESTING_LAST_CHANNEL_FILE"] = lastChannel.path
        app.launchInEnglish()
        XCTAssertTrue(app.row(0).waitForExistence(timeout: 10), "the channel list never appeared")
        app.row(0).tap()
        app.waitForEngine("playing loads=1")
        let stored = XCTNSPredicateExpectation(
            predicate: NSPredicate { _, _ in ((try? String(contentsOf: lastChannel, encoding: .utf8)) ?? "").isEmpty == false },
            object: nil)
        XCTAssertEqual(XCTWaiter().wait(for: [stored], timeout: 10), .completed, "the channel was never stored")
        app.terminate()

        app = XCUIApplication()
        app.launchArguments = ["-ui-testing-live", "channels", "-ui-testing-keep-session", "-ui-testing-no-launch-channel"]
        app.launchEnvironment["UITESTING_PLAYBACK"] = "fail-\(reason)"
        app.launchEnvironment["UITESTING_LAST_CHANNEL_FILE"] = lastChannel.path
        app.launchEnvironment.merge(environment) { _, new in new }
        app.launchInEnglish()
        return app
    }

    // session-restore-and-recently-watched/a-channel-that-fails-at-launch-gives-way-to-the-list
    func testALaunchChannelThatFailsGivesWayToTheList() throws {
        let app = try relaunchFailing("notFound")
        let banner = app.element("browse.banner.notResponding.text")
        XCTAssertTrue(banner.waitForExistence(timeout: 20), "no banner for the launch channel")
        XCTAssertEqual(banner.label, "News One isn't responding")
        XCTAssertTrue(app.element("browse.player.notResponding").exists, "the picture rests")
        XCTAssertFalse(app.element("player.error").exists, "the error waits")
        XCTAssertTrue(app.element("browse.list").exists)

        app.element("browse.banner.notResponding.retry").tap()

        app.waitForEngine("playing loads=2")
        XCTAssertTrue(waitUntilGone(app.element("browse.banner.notResponding")), "the banner stayed")
        XCTAssertFalse(app.element("player.error").exists)
    }

    // session-restore-and-recently-watched/a-channel-that-fails-at-launch-gives-way-to-the-list, touch the picture
    func testTouchingTheRestingPictureShowsTheError() throws {
        let app = try relaunchFailing("notFound")
        let picture = app.element("browse.player.notResponding")
        XCTAssertTrue(picture.waitForExistence(timeout: 20), "the picture never rested")

        picture.tap()

        XCTAssertTrue(app.element("player.error").waitForExistence(timeout: 5), "no error")
        XCTAssertFalse(app.element("browse.banner.notResponding").exists, "the banner went")
    }

    // session-restore-and-recently-watched/a-channel-that-fails-at-launch-gives-way-to-the-list, offline
    func testALaunchChannelOfflineShowsTheErrorAtOnce() throws {
        // Offline long enough for the error to be seen before the connection returns.
        let app = try relaunchFailing("offline", environment: ["UITESTING_NETWORK_SECONDS": "60"])
        XCTAssertTrue(app.element("player.error").waitForExistence(timeout: 20), "no error")
        XCTAssertFalse(app.element("browse.banner.notResponding").exists)
    }

    private func waitUntilGone(_ element: XCUIElement, timeout: TimeInterval = 5) -> Bool {
        let gone = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: element)
        return XCTWaiter().wait(for: [gone], timeout: timeout) == .completed
    }

    // player-controls-and-playback-errors/a-failed-stream-says-what-went-wrong
    // player-controls-and-playback-errors/error-messages-for-each-reason
    func testAFailedChannelSaysWhatWentWrong() throws {
        let app = try launchFailing("notFound")

        XCTAssertEqual(app.element("player.error.title").label, "Stream not found")
        XCTAssertEqual(
            app.element("player.error.body").label,
            "Home returned 404 for this channel. The channel may have moved or been removed by the provider.")
        XCTAssertTrue(app.element("player.retry").exists)
        XCTAssertTrue(app.element("browse.nowPlaying").exists, "the channel name stays under the error")
        XCTAssertFalse(app.element("browse.player.controls").exists, "no controls over the error")
    }

    // player-controls-and-playback-errors/a-failed-stream-says-what-went-wrong, Channels after Try again
    // player-controls-and-playback-errors/go-to-another-group-from-the-error
    func testChannelsOpensTheGroupsOnTheOpenGroupAndPlaysAChannelFromAnother() throws {
        let app = try launchFailing("notFound", environment: ["UITESTING_FAIL_ONLY": "news-one.ts"])
        let channels = app.element("player.channels")
        XCTAssertTrue(channels.exists)
        XCTAssertEqual(channels.label, "Channels")

        channels.tap()

        XCTAssertTrue(app.element("browse.groups.sheet").waitForExistence(timeout: 5), "no Groups sheet")
        XCTAssertTrue(app.element("browse.group.1").isSelected, "All channels, the open group, has the checkmark")
        app.element("browse.group.3").tap()
        XCTAssertTrue(app.element("browse.groups.sheet").waitForNonExistence(timeout: 5), "picking closes the sheet")
        app.expectOpenGroup("Sport", row: "browse.group.3")
        XCTAssertTrue(app.row(2).waitForExistence(timeout: 5), "Sport lists Sport One")
        app.row(2).tap()

        app.waitForEngine("playing loads=2")
        XCTAssertTrue(waitUntilGone(app.element("player.error")), "the error stayed")
    }

    // player-controls-and-playback-errors/go-to-another-group-from-the-error, from full screen
    func testChannelsInFullScreenLeavesItForTheGroups() throws {
        let app = try launchFailing("notFound")
        XCUIDevice.shared.orientation = .landscapeLeft
        XCTAssertTrue(waitUntilGone(app.element("browse.list")), "the list stayed on screen")

        app.element("player.channels").tap()

        XCTAssertTrue(app.element("browse.groups.sheet").waitForExistence(timeout: 5), "no Groups sheet")
        XCTAssertTrue(app.element("browse.group.1").isSelected, "All channels, the open group, has the checkmark")
        XCTAssertFalse(app.element("browse.player.fullscreen").exists, "full screen ended")
    }

    // player-controls-and-playback-errors/try-again-or-recover-on-its-own
    func testTryAgainLoadsTheSameChannel() throws {
        let app = try launchFailing("notFound")

        app.element("player.retry").tap()

        app.waitForEngine("playing loads=2")
        XCTAssertTrue(waitUntilGone(app.element("player.error")), "the error stayed")
    }

    // player-controls-and-playback-errors/try-again-or-recover-on-its-own, the network returns
    func testTheConnectionComingBackLoadsAgain() throws {
        let app = try launchFailing("offline", environment: ["UITESTING_NETWORK_SECONDS": "4"])
        XCTAssertEqual(app.element("player.error.title").label, "You're offline")

        app.waitForEngine("playing loads=2")
        XCTAssertTrue(waitUntilGone(app.element("player.error")), "the error stayed")
    }

    // player-controls-and-playback-errors/a-failed-stream-says-what-went-wrong, full screen
    func testInFullScreenTheErrorNamesTheChannelAndKeepsExit() throws {
        let app = try launchFailing("notFound")

        XCUIDevice.shared.orientation = .landscapeLeft
        XCTAssertTrue(waitUntilGone(app.element("browse.list")), "the list stayed on screen")
        XCTAssertTrue(app.element("player.error.channel").label.hasSuffix("News One"))
        let exit = app.element("browse.player.fullscreen")
        XCTAssertTrue(exit.waitForExistence(timeout: 3))
        XCTAssertEqual(exit.label, "Exit full screen")
    }
}
