## MODIFIED Requirements

### Requirement: A failed stream says what went wrong
The system SHALL replace the picture of a failed channel with a title, a plain explanation naming the source, a "Try again" button and, on Live, a "Channels" button unless the groups are already on screen or "Sign in" takes its place, close any panel, picker or Picture in Picture window first, and keep the channel name visible on iPhone, iPad and Mac. The one exception is a channel the app tuned by itself at launch that fails before it played, which gives way to the list as "A channel that fails at launch gives way to the list" in session-restore-and-recently-watched says.

#### Scenario: The error screen
- **GIVEN** a channel whose playback has failed
- **WHEN** the player is shown
- **THEN** the picture is replaced by a title, a plain explanation naming the source, and a "Try again" button followed by a "Channels" button, apart from the cases "Go to another group from the error" names
- **AND** any open panel, picker or Picture in Picture window closes first
- **AND** on iPhone, iPad and Mac the channel name stays visible

#### Scenario: The error on Apple TV
- **GIVEN** a failed channel on Apple TV
- **WHEN** the error shows
- **THEN** "Try again" is focused with "Channels" or "Sign in" beside it, and a line names the source and when it was tried and says how to change channel
- **AND** swiping up or down still changes channel

#### Scenario: Behind another screen
- **GIVEN** the overlay, guide or another tab is open
- **WHEN** the stream fails
- **THEN** the error is drawn in the player behind them

#### Scenario: VoiceOver and large text
- **GIVEN** VoiceOver is on or the text size is large
- **WHEN** the error appears
- **THEN** VoiceOver reads its title and explanation once, and the explanation wraps

#### Scenario: The launch channel fails
- **GIVEN** the channel the app tuned at launch fails before it played, the user has done nothing since, and the failure is about the channel
- **WHEN** the player is shown
- **THEN** the error waits until the user touches the picture, closes the banner or presses Menu, and Try again, a pick or a change of channel loads a channel instead
