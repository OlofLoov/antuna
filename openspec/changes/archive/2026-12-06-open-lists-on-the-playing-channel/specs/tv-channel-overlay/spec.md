## MODIFIED Requirements

### Requirement: It opens where the user left off
The system SHALL open the overlay with the playing channel highlighted, on the group the user last tuned from when that group holds it, else on the playing channel's own group, else on All channels. With nothing playing it SHALL open the group last tuned from, or All channels, at its first channel. A playing channel no longer in the channel list SHALL open All channels at its first channel.

#### Scenario: The playing channel is in the last group
- **GIVEN** a channel is playing and the user last tuned from a group that holds it
- **WHEN** the overlay opens
- **THEN** that group is chosen and the playing channel is highlighted

#### Scenario: The playing channel is far down the group
- **GIVEN** the user tuned a channel hundreds of rows down a group
- **WHEN** the overlay opens
- **THEN** the playing channel has focus, in view, without scrolling

#### Scenario: The playing channel is not in the last group
- **GIVEN** the user last tuned from a group that does not hold the playing channel, as after swiping left for the previous channel, playing from Recents or Search
- **WHEN** the overlay opens
- **THEN** the playing channel's own group is chosen and the playing channel is highlighted

#### Scenario: Nothing playing
- **GIVEN** no channel is playing and the user last tuned from a group
- **WHEN** the overlay opens
- **THEN** that group is chosen and its first channel is highlighted

#### Scenario: The playing channel is gone
- **GIVEN** the playing channel is no longer in the channel list
- **WHEN** the overlay opens
- **THEN** All channels is chosen with its first channel highlighted
