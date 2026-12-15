## MODIFIED Requirements

### Requirement: A dropped stream shows that it is reconnecting
The system SHALL keep the last picture and show the waiting spinner while a dropped channel, film or episode reconnects, add the line "Connection lost. Reconnecting…" under it after three seconds, show no attempt count, and show the error with Try again only when the engine gives up or reports a failure reconnecting cannot fix.

#### Scenario: Reconnecting
- **GIVEN** a channel, film or episode that drops while playing and the engine reconnecting
- **WHEN** the player is shown
- **THEN** the last picture stays and the spinner shows over it at once
- **AND** after three seconds "Connection lost. Reconnecting…" shows under the spinner, in the place and style of the slow-source line
- **AND** no attempt number or count shows

#### Scenario: Waiting between attempts
- **GIVEN** the engine reconnecting
- **WHEN** it buffers or loads between attempts, or starts the next attempt
- **THEN** the spinner and the line stay as they are, and the slow-source line does not replace them

#### Scenario: A stall that becomes a drop
- **GIVEN** the slow-source line shows under the spinner
- **WHEN** the engine starts reconnecting
- **THEN** "Connection lost. Reconnecting…" takes its place at once

#### Scenario: A quick recovery
- **GIVEN** the engine reconnecting
- **WHEN** the stream plays again within three seconds
- **THEN** the spinner goes and the line never shows

#### Scenario: Giving up
- **GIVEN** the engine is reconnecting
- **WHEN** it gives up or reports a failure reconnecting cannot fix
- **THEN** the spinner goes and the error with Try again shows
