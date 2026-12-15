## MODIFIED Requirements

### Requirement: A dropped channel reconnects
The system SHALL reconnect a channel that drops, stalls over 10 seconds or loses the internet after playing, with up to 8 attempts holding the last frame, resume a film at the time it dropped, reset the count after a minute of play, and fail with the last reason when attempts run out or a minute has passed since the drop with no play. A shorter stall SHALL hold the picture and sound where they stopped and play on from there once a second of the stream has come in, with no new connection.

#### Scenario: Reconnecting
- **GIVEN** a channel that drops, stalls for more than 10 seconds or loses the internet after it was playing
- **WHEN** the engine reconnects
- **THEN** it reports numbered attempts, up to 8, with the last frame held
- **AND** when attempts run out it fails with the last reason

#### Scenario: A connection that stays dead
- **GIVEN** a channel or film that dropped, where every attempt waits for a connection that never answers
- **WHEN** a minute has passed since the drop and nothing has played
- **THEN** the next drop fails with the last reason instead of trying again, so the error shows about a minute after the drop instead of after minutes

#### Scenario: A film drops
- **GIVEN** a film or episode that drops while playing with the user's language picks
- **WHEN** it reconnects
- **THEN** it resumes at the time on screen when it dropped, not at the time it was opened at, with the language picks kept

#### Scenario: A reconnect that opens but never plays
- **GIVEN** a reconnect whose new connection opens but sends no picture
- **WHEN** 10 seconds pass without play
- **THEN** it counts as another drop and the next attempt starts, or the stream fails when none are left

#### Scenario: Steady play and short stalls
- **GIVEN** a channel reconnected earlier
- **WHEN** it plays steadily for a minute, or stalls briefly
- **THEN** the count starts over after the minute, and a short stall recovers without a new connection

#### Scenario: A provider that pauses and goes on at its usual pace
- **GIVEN** a live channel whose provider stops sending for two seconds, then sends at the pace the channel plays
- **WHEN** the data comes back
- **THEN** the picture and sound go on from the frame they stopped at, in step, within a second or two
- **AND** no reconnect attempt shows and no new connection is made

#### Scenario: A provider slower than the picture after a reconnect
- **GIVEN** a live channel that dropped and reconnected to a provider sending slower than the channel plays
- **WHEN** the first picture of the new connection is on screen and nothing more has come in
- **THEN** the channel shows as buffering, holding that picture, and plays once a second of the stream has come in
- **AND** a drop while it buffers reconnects with the next numbered attempt

#### Scenario: Leaving the app during a reconnect
- **GIVEN** a channel is reconnecting
- **WHEN** the user leaves the app
- **THEN** the attempts stop rather than connecting in the background
