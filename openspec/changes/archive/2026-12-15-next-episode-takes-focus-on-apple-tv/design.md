# Design

The screen is `TV-Title-Player-NextButton`. Its note changes from "never takes focus on its own" to taking focus when it shows; the drawing already shows the button focused. The card stays as `TV-Title-Player-UpNext`.

## Decisions

### 1. When the button takes focus

Options:

- **When it shows and the picture has focus, unless the viewer moved focus off it since it showed** (chosen). Select is then the one press the owner asks for. Focus on the bar's button or in the panel stays where the viewer put it.
- Every time it shows, wherever focus is. That pulls focus out of the bar's button or the panel while the viewer is choosing subtitles.
- Leave focus on the picture and make select on the picture play the next episode while the button shows. Select would stop pausing in the last minute, and the button would look unfocused while acting focused.

"Moved off it" is Back on the button, or up or down from it. A scan hides the button, and focus going back to the picture then is not the viewer's choice, so the button takes focus again when the scan ends. The flag clears when the episode leaves the button's minute: moving back past it, or the card replacing it. Coming back into the last minute gives focus again.

### 2. Select with a slide's target

A slide while paused sets a target on the bar; select on the picture plays from it. With focus on the button, select would play the next episode instead. The button's select plays from the target while one shows, and Back cancels the target before it moves focus. The button does not take focus while a target shows; it takes focus once the target is played or cancelled.

### 3. The picture and the focus engine

While the button has focus the picture is disabled (`pictureReachable`), as it was after a swipe down. Swipes left and right then find nothing to focus, and the remote's clicks and slides reach `TitleRemote` behind the layer, as they do for the card.

### 4. Play now has its own focus value

The button and Play now used to share `TitlePanelFocus.nextEpisode`. With the button holding focus when the card replaces it, setting the same value again changes nothing, and focus is left to whatever SwiftUI does with the removed view. Play now gets `.playNow`, so the card's appearance is a real focus change, as it was when focus came from the picture.

## Identifiers

- `TitleRemoteMoves.takesFocus(focus:buttonShows:declined:scrubbing:)`
- `TitleRemoteMoves.selectPlaysNext(scrubbing:)`
- `TitlePanelFocus.playNow`
- `TitleRemoteLayer.declined`, true once the viewer moved focus off the button while it shows
- Tests: `TitleRemoteMovesTests`, `ShelfTVUITests.testTheNextEpisodeButtonTakesFocusAndSelectPlaysIt`, `ShelfTVUITests.testBackLeavesTheButtonAndTheCardTakesFocus`
