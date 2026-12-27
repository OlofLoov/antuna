import XCTest

/// The tvos-shell capability on Apple TV. Each test launches the app with
/// `-ui-testing-shell <scenario>` (`UITestingShell`): two scripted sources on
/// an in-memory store and a recording engine whose state the
/// `shell.debug.engine` probe reads as `"<state> loads=<n> file=<name>"`.
@MainActor
final class ShellUITests: XCTestCase {
    let remote = XCUIRemote.shared
    var app = XCUIApplication()

    override func setUp() {
        continueAfterFailure = false
    }

    /// `failing` shows the error at launch, since its tests are about the
    /// error and not the overlay a failed launch channel opens (PlayerErrorTVUITests).
    func launch(_ scenario: String, environment: [String: String] = [:]) {
        app = XCUIApplication()
        app.launchArguments = ["-ui-testing-shell", scenario] + (scenario == "failing" ? ["-ui-testing-error-at-launch"] : [])
        app.launchEnvironment.merge(environment) { $1 }
        app.launchInEnglish()
    }

    func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any)[identifier].firstMatch
    }

    func elements(prefix: String) -> XCUIElementQuery {
        app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", prefix))
    }

    func press(_ button: XCUIRemote.Button, times: Int = 1) {
        for _ in 0..<times { remote.press(button) }
    }

    func expect(
        _ element: XCUIElement, _ predicate: String, timeout: TimeInterval = 10, file: StaticString = #filePath, line: UInt = #line
    ) {
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate(format: predicate), object: element)
        let result = XCTWaiter().wait(for: [expectation], timeout: timeout)
        XCTAssertEqual(result, .completed, "\(element) never matched \(predicate)", file: file, line: line)
    }

    /// Presses `button` and waits for `target` to take focus. tvOS can drop
    /// a press while a list that just appeared settles; when focus is still
    /// on `origin` after three seconds the press is sent once more. A press
    /// that landed moves focus off `origin`, so this never overshoots.
    func press(
        _ button: XCUIRemote.Button, toFocus target: XCUIElement, from origin: XCUIElement,
        file: StaticString = #filePath, line: UInt = #line
    ) {
        press(button)
        let focused = XCTNSPredicateExpectation(predicate: NSPredicate(format: "hasFocus == true"), object: target)
        if XCTWaiter().wait(for: [focused], timeout: 3) == .completed { return }
        let afterFirst = focusedElements()
        if origin.hasFocus { press(button) }
        let again = XCTNSPredicateExpectation(predicate: NSPredicate(format: "hasFocus == true"), object: target)
        guard XCTWaiter().wait(for: [again], timeout: 10) != .completed else { return }
        XCTFail(
            "\(target) never took focus; after the first press: \(afterFirst); now: \(focusedElements())",
            file: file, line: line)
    }

    func expectFocus(_ identifier: String, file: StaticString = #filePath, line: UInt = #line) {
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate(format: "hasFocus == true"), object: element(identifier))
        guard XCTWaiter().wait(for: [expectation], timeout: 10) != .completed else { return }
        XCTFail("\(identifier) never took focus; focused: \(focusedElements())", file: file, line: line)
    }

    /// What has focus, for failure messages.
    func focusedElements() -> String {
        let focused = app.descendants(matching: .any).matching(NSPredicate(format: "hasFocus == true"))
        return focused.allElementsBoundByIndex
            .map { "[\($0.identifier) type \($0.elementType.rawValue) label '\($0.label)']" }
            .joined(separator: " ")
    }

    func expectEngine(_ summary: String, file: StaticString = #filePath, line: UInt = #line) {
        expect(element("shell.debug.engine"), "value == '\(summary)'", file: file, line: line)
    }

    func expectGone(_ identifier: String, timeout: TimeInterval = 10, file: StaticString = #filePath, line: UInt = #line) {
        expect(element(identifier), "exists == false", timeout: timeout, file: file, line: line)
    }

    /// The channel overlay's rows in the shown group, top to bottom.
    /// Only the rows themselves: their logo, progress and catch-up parts
    /// share the prefix.
    func overlayRows() -> XCUIElementQuery {
        app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "overlay.channel."))
    }

    /// The `channels` scenario with its first channel playing full screen
    /// and the info bar from the launch tune gone again.
    func launchPlaying(environment: [String: String] = [:]) {
        launch("channels", environment: environment)
        expectEngine("playing loads=1 file=a1.ts")
        expectFocus("shell.picture")
        expectGone("zapBar.bar", timeout: 10)
    }
}

// MARK: The bar

extension ShellUITests {
    // tvos-shell/the-tabs-in-order
    func testTabsInOrder() {
        launchPlaying()
        press(.menu)
        let order = [
            "shell.tab.live", "shell.tab.guide", "shell.tab.movies", "shell.tab.series", "shell.tab.search", "shell.settings",
        ]
        var previous = -CGFloat.infinity
        for identifier in order {
            let item = element(identifier)
            XCTAssertTrue(item.waitForExistence(timeout: 10), "\(identifier) missing in \(app.debugDescription)")
            XCTAssertGreaterThan(item.frame.minX, previous, "\(identifier) is out of order")
            previous = item.frame.minX
        }
        // Search is the system search tab, a magnifying glass that VoiceOver reads as Search.
        XCTAssertEqual(element("shell.tab.search").label, "Search")
        XCTAssertFalse(element("shell.clock").exists, "the bar holds no clock")
    }

    // tvos-shell/the-tab-bar-sits-in-the-same-place-on-every-tab
    func testTheBarSitsInTheSamePlaceOnEveryTab() {
        launchPlaying()
        press(.menu)
        expectFocus("shell.tab.live")
        let screen = app.windows.firstMatch.frame
        // Series never has focus here, so its frame does not grow with the highlight.
        func series() -> CGRect { element("shell.tab.series").frame }
        let overLive = series()
        let live = element("shell.tab.live").frame
        let settings = element("shell.settings").frame
        // The system bar's own insets, the same at both ends: no padding of the app's.
        XCTAssertEqual(screen.midX - live.minX, settings.maxX - screen.midX, accuracy: 4, "the tabs sit on the screen's center")

        func check(_ tab: String, file: StaticString = #filePath, line: UInt = #line) {
            let frame = series()
            XCTAssertEqual(frame.minX, overLive.minX, accuracy: 1, "\(tab) moves the bar sideways", file: file, line: line)
            XCTAssertEqual(frame.minY, overLive.minY, accuracy: 1, "\(tab) moves the bar up or down", file: file, line: line)
            XCTAssertEqual(app.tabBars.firstMatch.frame.minY, 46, accuracy: 2, "\(tab) puts the bar elsewhere", file: file, line: line)
        }
        check("Live")

        press(.right, toFocus: element("shell.tab.guide"), from: element("shell.tab.live"))
        press(.select)
        expectFocus("guide.grid")
        press(.menu)
        expectFocus("shell.tab.guide")
        check("the Guide")
        XCTAssertGreaterThanOrEqual(
            element("shell.player").frame.minY, app.tabBars.firstMatch.frame.maxY, "the bar leaves the small picture uncovered")

        press(.right, toFocus: element("shell.tab.movies"), from: element("shell.tab.guide"))
        press(.select)
        // Menu before Movies has focus would reach the Home Screen.
        expectFocus("movies.hero.play")
        press(.menu)
        expectFocus("shell.tab.movies")
        check("Movies")

        for _ in 0..<4 where !element("shell.settings").hasFocus {
            press(.right)
            Thread.sleep(forTimeInterval: 0.5)
        }
        expectFocus("shell.settings")
        check("Settings")
        XCTAssertGreaterThan(element("shell.settings").frame.minX, element("shell.tab.search").frame.maxX, "Settings is the last tab")
    }

    // tvos-shell/menu-shows-the-tab-bar-over-the-picture
    func testMenuShowsBarOverPicture() {
        launchPlaying()
        press(.menu)
        expectFocus("shell.tab.live")
        expect(element("shell.player"), "value == 'dimmed'")
        expectEngine("playing loads=1 file=a1.ts")
    }

    // tvos-shell/menu-shows-the-tab-bar-over-the-picture
    func testMenuOverFailedStreamKeepsItFailed() {
        launch("failing")
        expectEngine("failed loads=1 file=a1.ts")
        // The tune shows the info bar, which takes the first Menu press.
        expectGone("zapBar.bar", timeout: 10)
        press(.menu)
        expectFocus("shell.tab.live")
        expect(element("shell.player"), "value == 'dimmed'")
        expectEngine("failed loads=1 file=a1.ts")
    }

    // tvos-shell/back-to-full-screen-from-the-tab-bar
    func testBackToFullScreen() {
        launchPlaying()
        for back: XCUIRemote.Button in [.down, .select] {
            press(.menu)
            expectFocus("shell.tab.live")
            press(back)
            expectGone("shell.tab.live")
            expect(element("shell.player"), "value == 'full'")
            expectEngine("playing loads=1 file=a1.ts")
        }
    }

    // tvos-shell/back-to-full-screen-from-the-tab-bar
    func testSelectLiveReloadsFailedStream() {
        launch("failing")
        expectEngine("failed loads=1 file=a1.ts")
        // The tune shows the info bar, which takes the first Menu press.
        expectGone("zapBar.bar", timeout: 10)
        press(.menu)
        expectFocus("shell.tab.live")
        press(.select)
        expectEngine("failed loads=2 file=a1.ts")
        expectGone("shell.tab.live")
    }

    // tvos-shell/the-page-follows-the-highlight-in-the-tab-bar
    func testThePageFollowsTheHighlightInTheBar() {
        launchPlaying()
        press(.menu)
        expectFocus("shell.tab.live")
        moveAlongTheBar(.right, to: "shell.tab.search")
        XCTAssertTrue(element("search.results").waitForExistence(timeout: 10))
        // tvos-shell/the-video-pauses-behind-movies-series-and-search
        expectEngine("paused loads=1 file=a1.ts")

        moveAlongTheBar(.left, to: "shell.tab.live")
        expectEngine("playing loads=1 file=a1.ts")
        expect(element("shell.player"), "value == 'dimmed'")
    }

    // tvos-shell/open-settings
    // design-system/content-clears-the-tab-bar, Settings' title clears the bar and the clock
    func testSettingsOpensOverPicture() {
        launchPlaying()
        press(.menu)
        expectFocus("shell.tab.live")
        moveAlongTheBar(.right, to: "shell.settings")
        press(.select)
        XCTAssertTrue(element("settings.addSource").waitForExistence(timeout: 10))
        // No channel plays while Settings shows.
        expectEngine("paused loads=1 file=a1.ts")
        let title = element("settings.title")
        XCTAssertTrue(title.exists, "no Settings title")
        for bar in ["shell.tab.live", "shell.settings", "shell.clock"] where element(bar).exists {
            XCTAssertFalse(title.frame.intersects(element(bar).frame), "the title overlaps \(bar)")
        }
        // The lead column shows the focused Sources row's footer.
        let footer = element("settings.iCloudFooter")
        for _ in 0..<8 where !footer.exists { press(.down) }
        XCTAssertTrue(footer.waitForExistence(timeout: 2), "no iCloud note beside the Sources rows")
        press(.menu)
        expectFocus("shell.settings")
    }

    // tvos-shell/open-settings
    // The owner heard the channel behind Settings; it pauses there and Live plays it on.
    func testSettingsPausesTheChannelAndLivePlaysItOn() {
        launchPlaying()
        press(.menu)
        expectFocus("shell.tab.live")
        moveAlongTheBar(.right, to: "shell.settings")
        expectEngine("paused loads=1 file=a1.ts")
        moveAlongTheBar(.left, to: "shell.tab.live")
        expectEngine("playing loads=1 file=a1.ts")
    }
}

// MARK: Tabs

extension ShellUITests {
    // tvos-shell/the-video-pauses-behind-movies-series-and-search
    func testMoviesPausesLiveAndLiveResumesIt() {
        launchPlaying()
        press(.menu)
        moveAlongTheBar(.right, to: "shell.tab.movies")
        press(.select)
        expectFocus("movies.hero.play")
        expectEngine("paused loads=1 file=a1.ts")

        press(.menu)
        expectFocus("shell.tab.movies")
        moveAlongTheBar(.left, to: "shell.tab.live")
        press(.select)
        expectEngine("playing loads=1 file=a1.ts")
    }

    // tvos-shell/back-from-a-tab-goes-to-the-tab-bar
    func testMenuFromTabReachesBar() {
        launchPlaying()
        press(.menu)
        moveAlongTheBar(.right, to: "shell.tab.movies")
        press(.select)
        expectFocus("movies.hero.play")
        press(.menu)
        expectFocus("shell.tab.movies")
        XCTAssertTrue(element("movies.hero.play").exists)

        press(.select)
        expectFocus("movies.hero.play")
        press(.up)
        expectFocus("movies.hero.play")
        XCTAssertFalse(element("shell.tab.movies").exists, "the system bar is not reached by swiping up")
    }

    // tvos-shell/back-from-a-tab-goes-to-the-tab-bar
    // tvos-shell/the-tabs-in-order
    func testMenuFromGuideShowsBar() {
        launchPlaying()
        press(.menu)
        press(.right)
        expectFocus("shell.tab.guide")
        press(.select)
        expectFocus("guide.grid")
        expectGone("shell.tab.guide")
        press(.menu)
        expectFocus("shell.tab.guide")
        expect(element("shell.player"), "value == 'dimmed'")
        XCTAssertFalse(element("shell.clock").exists)
        XCTAssertTrue(element("guide.clock").exists)
        XCTAssertTrue(element("guide.grid").exists)
    }

    /// Waits for the app to leave the foreground, as Back to the Home Screen does.
    func expectHomeScreen(file: StaticString = #filePath, line: UInt = #line) {
        let left = app.wait(for: .runningBackgroundSuspended, timeout: 10) || app.state == .runningBackground
        XCTAssertTrue(left, "the app stayed in the foreground, state \(app.state.rawValue)", file: file, line: line)
    }

    /// Presses Back until the app leaves the foreground, at most `limit`
    /// times, as a TV remote with only Back and arrows would. Returns the
    /// number of presses it took.
    @discardableResult
    func pressBackUntilHome(limit: Int, file: StaticString = #filePath, line: UInt = #line) -> Int {
        for count in 1...limit {
            press(.menu)
            if app.wait(for: .runningBackgroundSuspended, timeout: 3) || app.state == .runningBackground { return count }
        }
        XCTFail("still in the app after \(limit) presses of Back; focused: \(focusedElements())", file: file, line: line)
        return limit
    }

    // tvos-shell/back-always-leads-out-of-the-app
    func testBackAlwaysLeavesLive() {
        launch("channels")
        expectEngine("playing loads=1 file=a1.ts")
        expectFocus("shell.picture")
        // The channel overlay, then the tab bar, then the Home Screen.
        press(.select)
        XCTAssertTrue(overlayRows().firstMatch.waitForExistence(timeout: 10))
        XCTAssertEqual(pressBackUntilHome(limit: 6), 3)
    }

    // tvos-shell/back-always-leads-out-of-the-app
    // tvos-shell/back-from-a-tab-goes-to-the-tab-bar
    func testBackAlwaysLeavesAGenreGrid() {
        launchPlaying()
        press(.menu)
        moveAlongTheBar(.right, to: "shell.tab.movies")
        press(.select)
        expectFocus("movies.hero.play")
        let chips = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH %@ AND hasFocus == true", "movies.genres."))
        for _ in 0..<10 where !chips.firstMatch.exists { press(.down) }
        let all = element("movies.genres.all")
        for _ in 0..<3 where !all.hasFocus { press(.right) }
        expectFocus("movies.genres.all")
        press(.select)
        XCTAssertTrue(element("movies.grid").waitForExistence(timeout: 10))
        // The grid, then the tab bar, then the Home Screen.
        XCTAssertEqual(pressBackUntilHome(limit: 6), 3)
    }

    // tvos-shell/back-from-the-tab-bar-goes-to-the-home-screen
    func testBackFromBarOverLiveGoesHome() {
        launchPlaying()
        press(.menu)
        expectFocus("shell.tab.live")
        press(.menu)
        expectHomeScreen()
    }

    // tvos-shell/back-from-the-tab-bar-goes-to-the-home-screen
    // tvos-shell/back-from-a-tab-goes-to-the-tab-bar
    func testBackFromMoviesGoesToBarThenHome() {
        launchPlaying()
        press(.menu)
        moveAlongTheBar(.right, to: "shell.tab.movies")
        press(.select)
        expectFocus("movies.hero.play")
        press(.menu)
        expectFocus("shell.tab.movies")
        press(.menu)
        expectHomeScreen()
    }

    // tvos-shell/back-from-a-tab-goes-to-the-tab-bar
    func testBackFromALowerRowScrollsToTheTop() {
        launchPlaying()
        press(.menu)
        moveAlongTheBar(.right, to: "shell.tab.movies")
        press(.select)
        expectFocus("movies.hero.play")
        let chips = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH %@ AND hasFocus == true", "movies.genres."))
        for _ in 0..<10 where !chips.firstMatch.exists { press(.down) }
        XCTAssertTrue(chips.firstMatch.exists, "never reached the genres; focused: \(focusedElements())")
        XCTAssertFalse(element("movies.hero.play").isHittable, "the banner scrolled away")

        press(.menu)
        expectFocus("shell.tab.movies")
        expect(element("movies.hero.play"), "isHittable == true")
        press(.down)
        expectFocus("movies.hero.play")
    }

    // tvos-shell/other-screens-can-send-the-user-somewhere
    // tvos-shell/channel-list-over-the-picture
    func testPickerTuneShowsLive() {
        launchPlaying()
        press(.select)
        XCTAssertTrue(element("overlay.channels").waitForExistence(timeout: 10))
        let rows = overlayRows()
        expect(rows.element(boundBy: 0), "hasFocus == true")
        press(.down, toFocus: rows.element(boundBy: 1), from: rows.element(boundBy: 0))
        press(.select)
        expectGone("overlay.channels")
        expectGone("shell.tab.live")
        expect(element("shell.player"), "value == 'full'")
        expectEngine("playing loads=2 file=a2.ts")
    }
}

// MARK: Before a channel plays

extension ShellUITests {
    // tvos-shell/a-loading-screen-at-launch
    // tvos-shell/the-loading-screen-tunes-in
    func testLoadingScreen() {
        launch("loading")
        XCTAssertTrue(element("shell.loading").waitForExistence(timeout: 10))
        XCTAssertEqual(element("shell.loadingMark").value as? String, "tuning")
        let rows = elements(prefix: "shell.loading.")
        XCTAssertEqual(rows.count, 2)
        for index in 0..<rows.count {
            XCTAssertEqual(rows.element(boundBy: index).value as? String, "loading")
        }
        press(.menu)
        expectFocus("shell.tab.live")
        moveAlongTheBar(.right, to: "shell.settings")
        press(.select)
        XCTAssertTrue(element("settings.addSource").waitForExistence(timeout: 10))
    }

    // tvos-shell/an-empty-screen-with-retry
    func testEmptyScreenRetry() {
        launch("empty")
        XCTAssertTrue(element("shell.empty").waitForExistence(timeout: 10))
        let lines = elements(prefix: "shell.empty.source.")
        XCTAssertEqual(lines.count, 2)
        let values = Set((0..<lines.count).compactMap { lines.element(boundBy: $0).value as? String })
        XCTAssertEqual(values, ["loaded:0", "waitingForLogin"])
        expectFocus("shell.empty.settings")
        press(.right)
        expectFocus("shell.retry")
        press(.select)
        XCTAssertTrue(element("shell.loading").waitForExistence(timeout: 10))
        XCTAssertFalse(element("shell.retry").exists)
        let focusedRow = elements(prefix: "shell.loading.").matching(NSPredicate(format: "hasFocus == true"))
        expect(focusedRow.firstMatch, "exists == true")
        expect(element("shell.loading.00000000-0000-0000-0000-00000000000A"), "value == 'loading'")
    }

    // tvos-shell/an-empty-screen-with-retry
    // design-system/empty-and-error-states-share-one-layout
    func testEmptyScreenOpensSettings() {
        launch("empty")
        expectFocus("shell.empty.settings")
        press(.select)
        XCTAssertTrue(element("settings.addSource").waitForExistence(timeout: 10))
    }

    // tvos-shell/an-empty-screen-with-retry
    func testEmptyScreenReachesSettingsFromTheTabBar() {
        launch("empty")
        expectFocus("shell.empty.settings")
        press(.menu)
        expectFocus("shell.tab.live")
        expect(element("shell.empty.settings"), "hasFocus == false")
        moveAlongTheBar(.right, to: "shell.settings")
        press(.select)
        XCTAssertTrue(element("settings.addSource").waitForExistence(timeout: 10))
    }
}
