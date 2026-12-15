## MODIFIED Requirements

### Requirement: Up next on the Siri Remote
The system SHALL give the Next episode button focus on Apple TV when it shows while the picture has focus, so select plays the next episode, while clicks left and right skip 10 seconds, play/pause pauses and a slide shows the bar. The button SHALL not take focus from the bar's Audio and Subtitles button or the panel, nor while a slide's target shows, and SHALL not take it again while it shows once the viewer moved focus off it. Swiping or clicking down from the picture SHALL reach the button, then the bar's Audio and Subtitles button. When the card shows, it SHALL take focus on Play now. Back with focus on the button or the card SHALL put focus back on the picture and, on the card, cancel it. Back with focus on the picture SHALL still close the episode.

#### Scenario: The button takes focus
- **GIVEN** an episode playing on Apple TV with focus on the picture
- **WHEN** it reaches its last minute and the Next episode button shows
- **THEN** the button has focus and grows, and select plays the next episode
- **AND** clicking left or right still skips 10 seconds and play/pause still pauses

#### Scenario: Back from the button
- **GIVEN** the Next episode button has focus
- **WHEN** the viewer presses Back
- **THEN** focus goes to the picture and the button stays, and select pauses
- **AND** the button does not take focus again on its own while it shows

#### Scenario: Reaching the button
- **GIVEN** the Next episode button showing with focus on the picture after Back
- **WHEN** the viewer swipes down
- **THEN** the button takes focus and grows, and select plays the next episode

#### Scenario: Past the button to audio and subtitles
- **GIVEN** the Next episode button has focus
- **WHEN** the viewer swipes down
- **THEN** the bar shows and its Audio and Subtitles button takes focus
- **AND** swiping up from it goes back to the Next episode button

#### Scenario: Focus is on the bar
- **GIVEN** the bar's Audio and Subtitles button has focus
- **WHEN** the Next episode button shows
- **THEN** focus stays on the bar's button

#### Scenario: A slide's target
- **GIVEN** the episode paused in its last minute with a slide's target on the bar
- **WHEN** the viewer presses select, with focus on the picture or on the Next episode button
- **THEN** the episode plays from the target and the next episode does not start

#### Scenario: The card takes focus
- **GIVEN** an episode playing on Apple TV
- **WHEN** the Up next card shows
- **THEN** Play now has focus, select plays the next episode, and clicking left or right still skips 10 seconds
- **AND** Back cancels the card and the episode plays on
