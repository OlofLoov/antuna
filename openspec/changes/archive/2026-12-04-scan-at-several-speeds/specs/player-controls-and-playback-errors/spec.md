## ADDED Requirements

### Requirement: Fast-forward and rewind in a movie or episode
The system SHALL fast-forward and rewind a playing or paused movie or episode at 2, 3 and 4 times real time on every platform, showing the picture where it gets to, the speed and the direction. While it scans the controls SHALL stay, the sound SHALL be off, and the time SHALL stay between the start and the end. Playing SHALL go on from where the scan is, and cancelling SHALL go back to where it began.

#### Scenario: Holding right on Apple TV
- **GIVEN** a movie playing on Apple TV
- **WHEN** the viewer holds right on the remote
- **THEN** the bar shows with "2×" and a fast-forward glyph in place of the play glyph
- **AND** the time on the bar runs at twice real time, the picture changes as it goes, and there is no sound

#### Scenario: Holding left on Apple TV
- **GIVEN** a movie playing on Apple TV
- **WHEN** the viewer holds left on the remote
- **THEN** the movie rewinds at 2×, with a rewind glyph and "2×" on the bar

#### Scenario: Changing speed on Apple TV
- **GIVEN** a movie fast-forwarding at 2× on Apple TV
- **WHEN** the viewer clicks right twice, then right again
- **THEN** the speed goes to 3×, then 4×, and stays at 4×
- **AND** clicking left from 4× goes to 3× and 2×, and the next click left rewinds at 2×

#### Scenario: Clicks without a scan on Apple TV
- **GIVEN** a movie playing on Apple TV with no scan running
- **WHEN** the viewer clicks left or right and lets go at once
- **THEN** the movie skips 10 seconds as before

#### Scenario: Playing from the scan on Apple TV
- **GIVEN** a movie fast-forwarding on Apple TV
- **WHEN** the viewer presses select or play/pause
- **THEN** the movie plays with sound from the time the bar shows, and the badge goes

#### Scenario: Menu during a scan on Apple TV
- **GIVEN** a movie fast-forwarding on Apple TV that started at 12:04
- **WHEN** the viewer presses Menu
- **THEN** the movie goes back to 12:04 and plays from there
- **AND** the next Menu closes the movie

#### Scenario: Long press on iPhone, iPad and Mac
- **GIVEN** a movie playing on iPhone, iPad or Mac with the controls showing
- **WHEN** the user presses and holds forward 10, or back 10
- **THEN** the movie fast-forwards, or rewinds, at 2× with the speed badge above the buttons
- **AND** each tap on forward 10 or back 10 while it scans steps the speed as clicks do on Apple TV

#### Scenario: Playing from the scan on iPhone, iPad and Mac
- **GIVEN** a movie scanning on iPhone, iPad or Mac
- **WHEN** the user taps play
- **THEN** the movie plays with sound from the time the controls show

#### Scenario: Dragging during a scan
- **GIVEN** a movie scanning on iPhone, iPad or Mac
- **WHEN** the user drags the scrubber
- **THEN** the scan stops, the time follows the finger, and on release the movie plays from there

#### Scenario: Scanning from pause
- **GIVEN** a movie paused on any platform
- **WHEN** the viewer starts a scan and then cancels it
- **THEN** the movie goes back to where it paused and stays paused
- **AND** playing instead plays from where the scan is

#### Scenario: The controls during a scan
- **GIVEN** a movie scanning on any platform
- **WHEN** the viewer leaves the remote, screen or keyboard alone
- **THEN** the controls stay up until the scan ends, then hide a few seconds after the movie plays again

#### Scenario: Reaching the end
- **GIVEN** a movie fast-forwarding 10 seconds from its end
- **WHEN** the time on the bar reaches the end
- **THEN** the scan stops and the movie finishes, as a skip past the end does

#### Scenario: Reaching the start
- **GIVEN** a movie rewinding 10 seconds from its start
- **WHEN** the time on the bar reaches the start
- **THEN** the scan stops and the movie plays from the beginning

#### Scenario: A server that cannot skip
- **GIVEN** a movie whose server cannot jump to a point
- **WHEN** the viewer holds right on Apple TV or long-presses forward 10
- **THEN** nothing scans, the movie keeps playing where it is, and the player says "This stream can't skip" for a few seconds

#### Scenario: The end of an episode
- **GIVEN** an episode with a next episode, scanning forward into its last minute
- **WHEN** the time on the bar passes 60 and 15 seconds before the end
- **THEN** neither the Next episode button nor the Up next card shows while the scan runs
- **AND** they show as usual once the episode plays again

#### Scenario: Still watching
- **GIVEN** a run of episodes that played without input
- **WHEN** the viewer starts or changes a scan
- **THEN** it counts as input, as a skip does, and "Still watching?" counts from there

#### Scenario: VoiceOver on iPhone, iPad and Mac
- **GIVEN** VoiceOver is on and focus is on back 10 or forward 10
- **WHEN** the user opens the actions
- **THEN** Rewind and Fast Forward are offered, and the badge reads "Fast-forwarding at 2 times speed" or "Rewinding at 3 times speed"
