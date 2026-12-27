## MODIFIED Requirements

### Requirement: Move around in a movie or episode
The system SHALL show the elapsed and remaining time of a playing movie or episode on a progress bar, SHALL skip back or forward 10 seconds, and SHALL move to any point the user drags or slides to, on every platform, never before the start or past the end.

#### Scenario: Skipping on iPhone and iPad
- **GIVEN** a movie playing on iPhone or iPad with the controls showing
- **WHEN** the user taps back 10 or forward 10
- **THEN** the movie moves 10 seconds that way and the times update

#### Scenario: Double tap on iPhone and iPad
- **GIVEN** a movie playing on iPhone or iPad
- **WHEN** the user double taps the left or right half of the picture
- **THEN** the movie skips back or forward 10 seconds

#### Scenario: Dragging the scrubber
- **GIVEN** the controls show on iPhone, iPad or Mac
- **WHEN** the user drags the scrubber
- **THEN** the elapsed time follows the finger or pointer while the picture stays put
- **AND** on release the movie plays from there, or stays paused there if it was paused

#### Scenario: Keys on a Mac
- **GIVEN** a movie playing on a Mac
- **WHEN** the user presses the left or right arrow key, or Space
- **THEN** the movie skips back or forward 10 seconds, or plays and pauses

#### Scenario: Clicking on Apple TV
- **GIVEN** a movie playing on Apple TV
- **WHEN** the user clicks left or right on the remote
- **THEN** the movie skips back or forward 10 seconds and the bar shows the new time

#### Scenario: Sliding while paused on Apple TV
- **GIVEN** a movie paused on Apple TV
- **WHEN** the user slides a finger left or right on the touch surface
- **THEN** a target time moves along the bar, shown above it, while the picture stays where it paused
- **AND** clicking left or right moves the target by 10 seconds
- **AND** select or play/pause plays from the target

#### Scenario: Putting the target back on Apple TV
- **GIVEN** the user moved the target time while paused on Apple TV
- **WHEN** they press Menu
- **THEN** the target goes away and the movie stays paused where it was
- **AND** the next Menu closes the movie

#### Scenario: Select on Apple TV
- **GIVEN** a movie playing on Apple TV with no target time
- **WHEN** the user clicks select
- **THEN** the movie pauses, and the next click plays it
- **AND** holding select still opens the audio and subtitles panel without pausing

#### Scenario: Skipping several times in a row
- **GIVEN** a movie playing at 10:00 on any platform
- **WHEN** the user skips forward 10 seconds five times in quick succession, faster than the movie can move
- **THEN** the bar shows 10:10, 10:20 and on to 10:50 with each press, and the movie lands at 10:50
- **AND** no press is lost, and the movie moves at most once while a move is on its way and once after it

#### Scenario: Skipping while the movie loads or reconnects
- **GIVEN** a movie that is still opening, or reconnecting after a drop
- **WHEN** the user skips forward or back
- **THEN** the bar shows the new time, and the movie moves there once it can, without saying "This stream can't skip"

#### Scenario: Skipping after a pause during a reconnect
- **GIVEN** a movie the user paused while it was reconnecting
- **WHEN** the user skips and then plays
- **THEN** it plays from the time the skip went to, not from where it was opened

#### Scenario: The ends of the title
- **GIVEN** a movie 5 seconds from its start or its end
- **WHEN** the user skips back or forward 10 seconds
- **THEN** it moves to the start, or to the end, which finishes it

#### Scenario: Back from the end
- **GIVEN** a movie that played to its end
- **WHEN** the user skips back or scrubs to an earlier point
- **THEN** it plays from there, not from the start

#### Scenario: A server that cannot skip
- **GIVEN** a movie whose server cannot jump to a point
- **WHEN** the controls show
- **THEN** the player says "This stream can't skip" with them, before the user presses anything
- **AND** skipping or scrubbing leaves the movie playing where it is and says it again for a few seconds

#### Scenario: Before the length is known
- **GIVEN** a title whose length the stream does not give
- **WHEN** the controls show
- **THEN** they show the elapsed time with no bar and no remaining time, and skipping back and forward still works

#### Scenario: VoiceOver
- **GIVEN** VoiceOver is on, on iPhone, iPad or Mac
- **WHEN** the user focuses the scrubber
- **THEN** it reads the elapsed time and the length, and swiping up or down skips forward or back 10 seconds

### Requirement: Fast-forward and rewind in a movie or episode
The system SHALL fast-forward and rewind a playing or paused movie or episode at 2, 3 and 4 times real time on every platform, showing the picture where it gets to, the speed and the direction. Each step of the scan SHALL show its picture before the next one starts, and the time on the bar SHALL be that of the picture shown. While it scans the controls SHALL stay, the sound SHALL be off, and the time SHALL stay between the start and the end. Playing SHALL go on from the picture shown, and cancelling SHALL go back to where it began.

#### Scenario: Holding right on Apple TV
- **GIVEN** a movie playing on Apple TV
- **WHEN** the viewer holds right on the remote
- **THEN** the bar shows with "2×" and a fast-forward glyph in place of the play glyph
- **AND** the picture moves through the movie at about twice real time, the time on the bar is that of the picture shown, and there is no sound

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

#### Scenario: A slow server or keyframes far apart
- **GIVEN** a movie whose server answers slowly, or whose file has a whole picture only every few seconds
- **WHEN** the viewer fast-forwards or rewinds
- **THEN** the picture changes with every step, fewer times a second when each step takes longer
- **AND** the time on the bar moves with the picture, never ahead of it

#### Scenario: A step that fails
- **GIVEN** a movie fast-forwarding
- **WHEN** a step cannot reach the server
- **THEN** the scan stops and the player shows the error with Try again, instead of the badge running on over a picture that does not change

#### Scenario: Before the movie plays
- **GIVEN** a movie that is still opening, reconnecting or showing an error
- **WHEN** the viewer holds right or left, or long-presses forward 10 or back 10
- **THEN** nothing scans and the movie goes on opening or reconnecting

#### Scenario: Holding after a touch on Apple TV
- **GIVEN** a movie paused on Apple TV, with a finger resting on the touch surface
- **WHEN** the viewer holds right or left
- **THEN** the target time the touch set goes away and the movie fast-forwards or rewinds from where it paused

#### Scenario: A long hold on iPhone, iPad and Mac
- **GIVEN** a movie playing on iPhone, iPad or Mac
- **WHEN** the user holds forward 10 for three seconds and lets go
- **THEN** the movie fast-forwards at 2× and the release does not step the speed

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
