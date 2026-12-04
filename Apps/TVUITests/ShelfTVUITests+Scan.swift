import XCTest

/// Fast-forward and rewind in the Apple TV movie player
/// (player-controls-and-playback-errors/fast-forward-and-rewind-in-a-movie-or-episode).
/// The scripted engine moves only on seeks, so the position probe shows
/// each move of the scan.
extension ShelfTVUITests {
    // player-controls-and-playback-errors/fast-forward-and-rewind-in-a-movie-or-episode, on Apple TV
    func testHoldingRightScansAndMenuGoesBack() {
        openMovies()
        press(.select)
        expect(element("shelf.debug.engine"), "value == 'playing 1.mp4 from 0'")
        press(.right, times: 3)
        expect(element("shelf.debug.position"), "value == 'at 30'")

        remote.press(.right, forDuration: 1)
        let badge = element("title.transport.scan")
        expect(badge, "label == 'Fast-forwarding at 2 times speed'")
        expect(element("shelf.debug.engine"), "value == 'paused 1.mp4 from 0'")
        expect(element("shelf.debug.position"), "value != 'at 30'")
        press(.right)
        expect(badge, "label == 'Fast-forwarding at 3 times speed'")
        press(.left, times: 2)
        expect(badge, "label == 'Rewinding at 2 times speed'")

        press(.menu)
        expect(badge, "exists == false")
        // Back where the scan began; a hold that also skipped would have begun at 40.
        expect(element("shelf.debug.position"), "value == 'at 30'")
        expect(element("shelf.debug.engine"), "value == 'playing 1.mp4 from 0'")
        XCTAssertTrue(element("movies.player").exists, "Menu ended the scan, not the movie")

        remote.press(.right, forDuration: 1)
        expect(badge, "exists == true")
        press(.playPause)
        expect(badge, "exists == false")
        expect(element("shelf.debug.engine"), "value == 'playing 1.mp4 from 0'")
        expect(element("shelf.debug.position"), "value != 'at 30'")
    }
}
