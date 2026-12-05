## ADDED Requirements

### Requirement: Sound and picture start in step
The system SHALL start a channel on the FFmpeg path with its sound in step with its picture, also when the provider sends the channel at the pace it plays and the sound comes later in the stream than the pictures it plays with. It SHALL wait at most a second and a half of the stream for the sound before it starts.

#### Scenario: Sound sent after its pictures
- **GIVEN** a live channel whose provider sends from the live edge at the pace the channel plays, with each sound packet up to a second behind the pictures it plays with
- **WHEN** the channel starts, with or without the live buffer
- **THEN** the sound plays in step with the picture from the first frame
- **AND** it stays in step as long as the provider keeps its pace

#### Scenario: A provider that sends a burst
- **GIVEN** a channel whose provider sends a few seconds at once when it connects
- **WHEN** the channel starts
- **THEN** it starts as fast as before, in step

#### Scenario: Sound that never comes
- **GIVEN** a channel that lists a sound track but sends no sound
- **WHEN** it starts
- **THEN** the picture plays within a second and a half of stream, without sound
