## ADDED Requirements

### Requirement: A channel that fails at launch gives way to the list
The system SHALL show the channel list instead of the error when the channel the app tuned by itself at launch fails, about the channel itself, before it ever played and before the user did anything. The channel SHALL stay the one playing and highlighted. The quiet SHALL end when the channel plays, or when the user picks a channel, tries again, changes channel or touches the picture, and a channel still failing then shows the error.

#### Scenario: Which failures are about the channel
- **GIVEN** the launch channel fails before it played
- **WHEN** the failure is not found, busy, a server error or other refusal, a time out, a server that stopped sending, an unreadable stream, an unreachable or insecure server, or a format or decoder the device lacks
- **THEN** the list comes first in place of the error

#### Scenario: On iPhone, iPad and Mac
- **GIVEN** the last channel, Sport One, plays again at launch on iPhone, iPad or Mac
- **WHEN** its stream fails before it played, for example with a 404
- **THEN** the picture area shows Sport One's logo and name, muted, on the dark ground, with no error
- **AND** a banner above the list says "Sport One isn't responding" with Try again and a close button
- **AND** Sport One stays highlighted in the list

#### Scenario: Try again from the banner
- **GIVEN** the banner says the launch channel isn't responding
- **WHEN** the user taps Try again
- **THEN** the banner goes, the spinner shows over the picture and the channel loads again
- **AND** if it fails again the error shows with Try again

#### Scenario: Touch the picture or close the banner
- **GIVEN** the banner says the launch channel isn't responding
- **WHEN** the user touches the picture or closes the banner
- **THEN** the banner goes and the error shows in the picture with Try again

#### Scenario: On Apple TV
- **GIVEN** the last channel, Sport One, tunes at launch on Apple TV, Live is in front and nothing is open over the picture
- **WHEN** its stream fails before it played
- **THEN** the channel overlay opens by itself on the group last used, with Sport One highlighted, over the dark ground instead of the error
- **AND** a line in the overlay says "Sport One isn't responding. Select it to try again." and never takes the highlight

#### Scenario: Menu on Apple TV
- **GIVEN** the overlay opened because the launch channel failed
- **WHEN** the user presses Menu
- **THEN** the overlay closes and the error shows with Try again focused

#### Scenario: A title page at launch on Apple TV
- **GIVEN** the title watched last opens its page at launch with the last channel behind it
- **WHEN** that channel fails
- **THEN** the error is drawn behind the page as before and no overlay opens

#### Scenario: The first channel after the 10 seconds
- **GIVEN** the last channel's source took more than 10 seconds and the first channel of the first source plays instead
- **WHEN** that channel fails before it played
- **THEN** it gives way to the list the same way

#### Scenario: Offline or a login problem
- **GIVEN** the last channel tunes at launch
- **WHEN** it fails because the device is offline, its login is not on this device or the provider refused the login
- **THEN** the error shows at once, as before

#### Scenario: After the user acted
- **GIVEN** the user picked a channel, changed channel or tried again since launch
- **WHEN** that channel fails
- **THEN** the error shows, as before

#### Scenario: Played, then dropped
- **GIVEN** the launch channel played
- **WHEN** it drops and reconnecting gives up
- **THEN** the error shows, as before

## MODIFIED Requirements

### Requirement: The last channel plays again
The system SHALL play the channel that was playing when the user left on iPhone, iPad and Mac once Live shows: at once when it was saved for launch, otherwise once its source has loaded.

#### Scenario: Return to Live
- **GIVEN** a channel was playing on iPhone, iPad or Mac when the user left
- **WHEN** they open Antuna and go to Live, and the channel was saved for launch or its source has loaded
- **THEN** that channel plays again and is highlighted in its list once the list shows

#### Scenario: Offline or slow at launch
- **GIVEN** the user opens Antuna offline, or with a slow or very large source, and the channel was not saved for launch
- **WHEN** Live opens
- **THEN** the restore waits, and completes once the source loads or the user retries after reconnecting

#### Scenario: The channel cannot be played
- **GIVEN** the restored channel cannot be found, or its source failed or is waiting for its login to sync
- **WHEN** Live opens
- **THEN** nothing plays, and the channel plays once its source loads unless the user picked another channel first

#### Scenario: The channel stopped working
- **GIVEN** the restored channel's stream no longer works
- **WHEN** it fails at launch before it played
- **THEN** the list comes first with a banner saying the channel isn't responding, as "A channel that fails at launch gives way to the list" says

### Requirement: The fresh list decides
The system SHALL check the channel it started from what was saved against the source's list once the list loads, and follow the list.

#### Scenario: The same stream
- **GIVEN** the saved channel is playing and the list arrives with the same channel and the same link
- **WHEN** the list loads
- **THEN** the channel plays on without loading again, and its number, catch-up and guide come from the list

#### Scenario: The link changed
- **GIVEN** the saved channel is playing and the list arrives with a different link for that channel
- **WHEN** the list loads
- **THEN** the channel is tuned again from the list's link

#### Scenario: The channel is gone
- **GIVEN** the saved channel is playing and the list no longer has it
- **WHEN** the list loads
- **THEN** on iPhone, iPad and Mac the channel stops and nothing plays, and on Apple TV the first channel of the first source to load plays instead

#### Scenario: The saved stream failed
- **GIVEN** the saved channel failed to start, for example because the provider changed its server
- **WHEN** the list loads with that channel
- **THEN** the channel is tuned again from the list's link

#### Scenario: The saved stream failed quietly
- **GIVEN** the saved channel failed at launch and gave way to the list, and the user has done nothing since
- **WHEN** the list loads with that channel and tunes it again
- **THEN** the new attempt is still the launch's: a failure stays quiet, and once the channel plays the banner or the overlay's line goes

#### Scenario: The list fails to load
- **GIVEN** the saved channel is playing
- **WHEN** its source fails to load
- **THEN** the channel plays on and the source shows its error as before
