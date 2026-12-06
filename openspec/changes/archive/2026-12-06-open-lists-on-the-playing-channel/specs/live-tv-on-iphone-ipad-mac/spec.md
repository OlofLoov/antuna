## MODIFIED Requirements

### Requirement: Pick a group
The system SHALL list the picked group's channels in order, opening on the playing channel when the group holds it and at the top otherwise, keep the playing channel playing and clear the filter. On iPad and Mac the list SHALL be headed by the group's name and count; on iPhone the group button SHALL open a Groups sheet with the built-in groups first, then every other group with its count and a checkmark on the open one. Empty Favorites SHALL say how to add a favorite.

#### Scenario: Picking Sport
- **GIVEN** a group "Sport" with 42 channels, none of them playing
- **WHEN** the user picks it in the sidebar, or in the Groups sheet on iPhone
- **THEN** the list shows those 42 channels in the catalogue's order, scrolled to the first
- **AND** the channel already playing keeps playing and the filter is cleared
- **AND** on iPad and Mac the list's header reads "Sport" and "42 channels"
- **AND** on iPhone the sheet closes and the group button reads "Sport" and 42

#### Scenario: The playing channel far down the group
- **GIVEN** a channel hundreds of rows down a group is playing, picked there or from Search
- **WHEN** Live shows that group, after picking it or on coming back to Live
- **THEN** the list opens with the playing channel in the middle, marked as playing
- **AND** scrolling up and down from there shows the channels next to it

#### Scenario: Opening the Groups sheet
- **GIVEN** an iPhone with Live or the Guide open on Sport
- **WHEN** the user taps the group button
- **THEN** a sheet titled "Groups" opens at half height with a search field, the built-in groups first and then every other group with its count
- **AND** Sport has a checkmark
- **AND** dragging the sheet up shows more groups, and dragging it down or tapping Close leaves Sport open

#### Scenario: Hidden and locked groups in the sheet
- **GIVEN** the user hid one group and locked another, and the locks are closed
- **WHEN** they open the Groups sheet
- **THEN** the hidden group is not listed
- **AND** the locked group is listed after the others with a lock and no count, and picking it closes the sheet and asks for the passcode

#### Scenario: Empty Favorites
- **GIVEN** the user has no favorites
- **WHEN** they pick Favorites on an iPhone or iPad
- **THEN** the list says "No favorites yet. Touch and hold a channel, or swipe it right, to add it."

#### Scenario: Empty Favorites on a Mac
- **GIVEN** the user has no favorites
- **WHEN** they pick Favorites on a Mac
- **THEN** the list says "No favorites yet. Right-click a channel to add it."

#### Scenario: Tens of thousands of channels
- **GIVEN** the user has tens of thousands of channels
- **WHEN** they open a large group and scroll
- **THEN** the list opens and scrolls without stalling

#### Scenario: VoiceOver reads a row
- **GIVEN** VoiceOver is on
- **WHEN** the user moves to a channel row
- **THEN** it is read as name, number, programme and time left, and every control has a label

#### Scenario: A long group name
- **GIVEN** a group whose name and channel count do not fit on one line of the list's header, such as "Todos los canales" and "5 canales" in Spanish
- **WHEN** the list shows that group on iPad or Mac
- **THEN** the count moves under the name, and the name gets the header's full width
