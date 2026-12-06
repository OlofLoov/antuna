import XCTest

/// Live's list opens on the channel playing, on iPhone, with Home's 600
/// Harbour channels from `-ui-testing-many-channels` on the scripted
/// sources of `UITestingShelf`.
@MainActor
final class LivePlayingRowUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    /// Harbour 450 is the 454th channel of Home, far below the screen.
    private let harbour450 = "browse.row.00000000-0000-0000-0000-0000000000E1.453"

    private func expect(
        _ element: XCUIElement, _ predicate: String, timeout: TimeInterval = 10, file: StaticString = #filePath, line: UInt = #line
    ) {
        let wait = XCTNSPredicateExpectation(predicate: NSPredicate(format: predicate), object: element)
        XCTAssertEqual(
            XCTWaiter().wait(for: [wait], timeout: timeout), .completed, "\(element) never matched \(predicate)", file: file, line: line)
    }

    /// The Groups sheet's row whose label starts with `name`.
    private func groupNamed(_ name: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH 'browse.group.' AND label BEGINSWITH %@", "\(name),")).firstMatch
    }

    private func pick(_ name: String, in app: XCUIApplication) {
        app.element("browse.groups").tap()
        let row = groupNamed(name, in: app)
        XCTAssertTrue(row.waitForExistence(timeout: 5), "no \(name) in the Groups sheet")
        row.tap()
        XCTAssertTrue(app.element("browse.groups.sheet").waitForNonExistence(timeout: 5), "the Groups sheet stayed open")
    }

    // live-tv-on-iphone-ipad-mac/pick-a-group, the playing channel far down the group
    // The list opened at its top, and the owner scrolled down the whole list to find the channel playing.
    func testTheListOpensOnThePlayingChannelFarDownTheGroup() throws {
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .phone, "the narrow layout tests run on an iPhone")
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing-shelf", "titles", "-ui-testing-reduce-motion", "-ui-testing-many-channels"]
        app.launchInEnglish()

        let tab = app.tabBars.buttons["Search"]
        XCTAssertTrue(tab.waitForExistence(timeout: 10))
        tab.tap()
        let field = app.element("search.field")
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        expect(field, "hasKeyboardFocus == true")
        field.typeText("Harbour 450")
        let result = app.element("search.result.channel.0")
        XCTAssertTrue(result.waitForExistence(timeout: 10))
        result.tap()

        // Live shows All channels with Harbour 450 in view.
        XCTAssertTrue(app.tabBars.buttons["Live"].isSelected)
        expect(app.element("browse.nowPlaying"), "label CONTAINS 'Harbour 450'")
        expect(app.element(harbour450), "isHittable == true")

        // Another group opens at its top; Harbour opens on Harbour 450.
        pick("News", in: app)
        expect(app.element(harbour450), "exists == false")
        pick("Harbour", in: app)
        expect(app.element(harbour450), "isHittable == true")
    }
}
