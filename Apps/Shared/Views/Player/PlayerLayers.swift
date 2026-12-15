import SwiftUI

/// The spinner over the picture, with the slow-source or reconnect line
/// under it once `PlayerModel` has one. Nothing while the picture plays.
struct PlayerWaitingLayer: View {
    let player: PlayerModel

    var body: some View {
        if let waiting = player.waiting {
            PlayerStatus.Waiting(caption: waiting.caption)
        }
    }
}
