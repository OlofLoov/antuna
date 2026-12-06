import XCTest

/// Moving between the overlay's columns in a provider-sized catalogue: the
/// `channels` scenario with 20 000 more channels in "Group 001" to "Group 300"
/// on Home playlist, whose Ungrouped group, with a1 playing, sits at the
/// bottom of the group column.
extension ShellUITests {
    func launchPlayingLarge(environment: [String: String] = [:]) {
        app = XCUIApplication()
        app.launchArguments = ["-ui-testing-shell", "channels", "-ui-testing-large-catalogue"]
        app.launchEnvironment.merge(environment) { $1 }
        app.launchInEnglish()
        expectEngine("playing loads=1 file=a1.ts")
        expectFocus("shell.picture")
        expectGone("zapBar.bar", timeout: 10)
    }

    /// Presses Down `rows` times at remote speed, then one row at a time
    /// until channel l`target` has focus. A loaded runner drops some of a
    /// fast burst of presses, and one at a time cannot overshoot.
    func pressDown(rows: Int, toChannel target: Int, file: StaticString = #filePath, line: UInt = #line) {
        press(.down, times: rows)
        let focused = overlayRows().matching(NSPredicate(format: "hasFocus == true")).firstMatch
        func current() -> Int? {
            guard focused.exists, let range = focused.label.range(of: #"Channel l(\d+)"#, options: .regularExpression) else { return nil }
            return Int(focused.label[range].dropFirst("Channel l".count))
        }
        var last = current()
        for _ in 0..<60 {
            Thread.sleep(forTimeInterval: 1)
            let now = current()
            if now == target { return }
            // Still moving: let the burst land before pressing again.
            if now != last {
                last = now
                continue
            }
            if let now, now < target { press(.down) }
        }
        expectFocusedRow("Channel l\(target),", timeout: 1, file: file, line: line)
    }

    /// The group row whose label holds `name`.
    func overlayGroup(_ name: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'overlay.group.' AND label CONTAINS %@", name)).firstMatch
    }

    /// Fails unless both group rows are where they were, after the column has had time to settle.
    func expectStill(
        _ shown: CGRect, _ shownRow: XCUIElement, _ neighbour: CGRect, _ neighbourRow: XCUIElement,
        file: StaticString = #filePath, line: UInt = #line
    ) {
        Thread.sleep(forTimeInterval: 1)
        XCTAssertEqual(shownRow.frame.midY, shown.midY, accuracy: 1, "the shown group moved", file: file, line: line)
        XCTAssertEqual(neighbourRow.frame.midY, neighbour.midY, accuracy: 1, "the group column scrolled", file: file, line: line)
    }

    // tv-channel-overlay/picking-a-group-shows-its-channels
    func testLeftLandsOnAGroupFarDownTheList() {
        launchPlayingLarge()
        openOverlay()
        expectFocusedRow("Channel a1")
        expect(element("overlay.channelsHeader"), "label CONTAINS 'UNGROUPED'")

        press(.left)
        expect(overlayGroup("Ungrouped"), "hasFocus == true")
        expect(element("overlay.channelsHeader"), "label CONTAINS 'UNGROUPED'")
        XCTAssertEqual(overlayRows().count, 3, "the list keeps the group's channels")
    }

    // tv-channel-overlay/picking-a-group-shows-its-channels
    // tv-channel-overlay/a-large-group-stays-light, each row keeps its own minute tick
    func testMovingBetweenTheColumnsInALargeCatalogue() {
        launchPlayingLarge()
        openOverlay()
        press(.left)
        expect(overlayGroup("Ungrouped"), "hasFocus == true")

        // Up through the last groups, as fast as the remote sends them.
        press(.up, times: 4)
        expect(overlayGroup("Group 297"), "hasFocus == true")
        expect(element("overlay.channelsHeader"), "label CONTAINS 'GROUP 297'")

        // Right lands on the group's first channel, l296.
        press(.right)
        expectFocusedRow("Channel l296,")
        // tv-channel-overlay/the-group-column-keeps-its-place
        let shown = overlayGroup("Group 297").frame
        let neighbour = overlayGroup("Group 293").frame

        // Far down the list, then back: left lands on Group 297 and the column stays put.
        pressDown(rows: 30, toChannel: 9296)
        press(.left)
        expect(overlayGroup("Group 297"), "hasFocus == true")
        expect(element("overlay.channelsHeader"), "label CONTAINS 'GROUP 297'")
        expectStill(shown, overlayGroup("Group 297"), neighbour, overlayGroup("Group 293"))

        // Right again comes back to the row left.
        press(.right)
        expectFocusedRow("Channel l9296,")

        // Another group's list opens at its first channel.
        press(.left)
        expect(overlayGroup("Group 297"), "hasFocus == true")
        expectStill(shown, overlayGroup("Group 297"), neighbour, overlayGroup("Group 293"))
        press(.up)
        expect(overlayGroup("Group 296"), "hasFocus == true")
        press(.right)
        expectFocusedRow("Channel l295,")
        expectEngine("playing loads=1 file=a1.ts")
    }

    /// Tunes channel l9296, 31 rows down Group 297, from the overlay.
    func tuneFarDownGroup297() {
        openOverlay()
        press(.left)
        expect(overlayGroup("Ungrouped"), "hasFocus == true")
        press(.up, times: 4)
        expect(overlayGroup("Group 297"), "hasFocus == true")
        press(.right)
        expectFocusedRow("Channel l296,")
        pressDown(rows: 30, toChannel: 9296)
        press(.select)
        expectGone("overlay.root")
        expectEngine("playing loads=2 file=l9296.ts")
    }

    // tv-channel-overlay/it-opens-where-the-user-left-off
    // Focus lands on a row the lazy list has not built when the overlay opens.
    func testTheOverlayReopensOnThePlayingChannelFarDownItsGroup() {
        launchPlayingLarge()
        tuneFarDownGroup297()
        openOverlay()
        expect(element("overlay.channelsHeader"), "label CONTAINS 'GROUP 297'")
        expectFocusedRow("Channel l9296,")
    }

    // tv-channel-overlay/it-opens-where-the-user-left-off, playing channel not in the last group
    // The overlay used to open Group 297 at its first row, with l9295 31 rows down another group.
    func testTheOverlayOpensOnThePlayingChannelOutsideTheLastGroup() {
        launchPlayingLarge(environment: ["UITESTING_RECENTS": "l9295"])
        tuneFarDownGroup297()
        expectGone("zapBar.bar", timeout: 10)
        // Swipe left plays l9295 from Recents and leaves Group 297 the last group tuned from.
        press(.left)
        expectEngine("playing loads=3 file=l9295.ts")
        expectGone("zapBar.bar", timeout: 10)
        openOverlay()
        expect(element("overlay.channelsHeader"), "label CONTAINS 'GROUP 296'")
        expectFocusedRow("Channel l9295,")
    }
}
