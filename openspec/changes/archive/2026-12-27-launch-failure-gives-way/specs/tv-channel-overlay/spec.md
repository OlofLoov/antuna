## MODIFIED Requirements

### Requirement: Select on the playing channel does not restart it
The system SHALL close the overlay without restarting the stream when the user selects the playing channel, resume a paused stream, and load a failed or never-started stream again.

#### Scenario: The playing channel is selected
- **GIVEN** the playing channel is highlighted
- **WHEN** the user presses select or chooses Watch
- **THEN** the overlay closes and the stream carries on without restarting

#### Scenario: Paused or failed
- **GIVEN** the playing channel is paused, failed or never started
- **WHEN** the user selects it in the overlay
- **THEN** a paused stream resumes, and one that failed or never started is loaded again

#### Scenario: The channel that failed at launch
- **GIVEN** the overlay opened by itself because the launch channel failed, with that channel highlighted
- **WHEN** the user selects it
- **THEN** the overlay closes, the spinner shows and the channel loads again
- **AND** if it fails again the error shows with Try again focused
