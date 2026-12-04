## ADDED Requirements

### Requirement: Fast-forward and rewind from the keyboard
The system SHALL fast-forward and rewind a movie or episode with Shift-Right Arrow and Shift-Left Arrow, listed in the Playback menu as Fast Forward and Rewind on iPad and Mac and dimmed where no movie or episode plays. A press SHALL start a scan at 2× or step a running one, as the player's buttons do, and Escape SHALL go back to where the scan began.

#### Scenario: The Playback menu in the movie player
- **GIVEN** a movie playing on a Mac
- **WHEN** the user opens the Playback menu
- **THEN** it lists Rewind with Shift-Left Arrow and Fast Forward with Shift-Right Arrow after the skip items

#### Scenario: Live
- **GIVEN** a channel playing on Live
- **WHEN** the user opens the Playback menu
- **THEN** Rewind and Fast Forward are dimmed

#### Scenario: Pressing the keys
- **GIVEN** a movie playing on a Mac or on an iPad or iPhone with a keyboard
- **WHEN** the user presses Shift-Right Arrow, then Shift-Right Arrow again
- **THEN** the movie fast-forwards at 2×, then 3×
- **AND** Space plays from where the scan is, and Escape goes back to where it began instead of closing the movie

#### Scenario: Right to left
- **GIVEN** the app is in Arabic
- **WHEN** the user presses Shift-Left Arrow in the movie player
- **THEN** the movie fast-forwards, as Left Arrow skips forward there
