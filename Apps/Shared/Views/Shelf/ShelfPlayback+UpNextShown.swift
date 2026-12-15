import AntennaCore
import SwiftUI

extension ShelfPlayback.UpNextShown {
    /// The card's words, nil while only the button shows.
    var card: NextEpisode.Content? {
        guard let heading = UpNextText.heading(offer) else { return nil }
        return NextEpisode.Content(
            title: UpNextText.title(episode), heading: heading, spoken: UpNextText.spoken(episode, offer: offer),
            picture: episode.thumbnailURL, number: episode.number)
    }

    var isButton: Bool { offer == .button }

    var isAsking: Bool { offer == .asking }

    /// Play now, or Keep watching for "Still watching?".
    var primary: String { isAsking ? UpNextText.keepWatching() : UpNextText.playNow() }
}
