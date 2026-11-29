## MODIFIED Requirements

### Requirement: A dropped channel reconnects
The system SHALL reconnect a channel that drops, stalls over 10 seconds or loses the internet after playing, with numbered attempts up to 8 over about 45 seconds holding the last frame, resume a film where it dropped, reset the count after a minute of play, and fail with the last reason when attempts run out. A shorter stall SHALL hold the picture and sound where they stopped and play on from there once a second of the stream has come in, with no new connection.

#### Scenario: Reconnecting
- **GIVEN** a channel that drops, stalls for more than 10 seconds or loses the internet after it was playing
- **WHEN** the engine reconnects
- **THEN** it reports numbered attempts, up to 8 over about 45 seconds, with the last frame held
- **AND** when attempts run out it fails with the last reason

#### Scenario: A film drops
- **GIVEN** a film that drops while playing with the user's language picks
- **WHEN** it reconnects
- **THEN** it resumes at the time it dropped with the language picks kept

#### Scenario: Steady play and short stalls
- **GIVEN** a channel reconnected earlier
- **WHEN** it plays steadily for a minute, or stalls briefly
- **THEN** the count starts over after the minute, and a short stall recovers without a new connection

#### Scenario: A provider that pauses and goes on at its usual pace
- **GIVEN** a live channel whose provider stops sending for two seconds, then sends at the pace the channel plays
- **WHEN** the data comes back
- **THEN** the picture and sound go on from the frame they stopped at, in step, within a second or two
- **AND** no reconnect attempt shows and no new connection is made

#### Scenario: Leaving the app during a reconnect
- **GIVEN** a channel is reconnecting
- **WHEN** the user leaves the app
- **THEN** the attempts stop rather than connecting in the background

## ADDED Requirements

### Requirement: A reconnect never goes back
The system SHALL resume a live channel after a reconnect no earlier than the last moment it showed, with or without the live buffer, and SHALL keep a viewer who is behind live in the buffer at their place while the connection comes back.

#### Scenario: Live at the edge
- **GIVEN** a live channel playing at live, from a provider whose new connections start with the last seconds it holds of the channel
- **WHEN** the channel drops and reconnects
- **THEN** the picture resumes at the next keyframe after the last frame shown, not at the start of what the provider sent
- **AND** up to two minutes of what the provider sends again are skipped, waiting at most four seconds for the moment shown before playing what comes

#### Scenario: Behind live in the buffer
- **GIVEN** a channel playing a minute behind live from the buffer
- **WHEN** the connection drops and comes back
- **THEN** the picture plays on from where it was, with no reconnect attempt shown and no jump back

#### Scenario: Reaching the gap
- **GIVEN** a channel in the buffer that reaches the gap a drop left
- **WHEN** it jumps to live
- **THEN** it starts no earlier than the last frame shown before the gap

#### Scenario: A provider that sends only what was shown
- **GIVEN** a provider whose new connection sends only what the viewer already saw and then closes
- **WHEN** the channel reconnects
- **THEN** the engine counts it as a stream that stopped sending and tries again with the next numbered attempt
- **AND** that attempt plays what the provider sends, from its first keyframe, as a channel that starts a short loop over on each connection needs

#### Scenario: Times that start over
- **GIVEN** a provider whose new connection carries times unrelated to the old one, after an encoder restart
- **WHEN** the channel reconnects
- **THEN** it plays from the first keyframe the new connection sends
