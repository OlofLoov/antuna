# session-restore-and-recently-watched Specification

## Purpose
Brings viewers back to the few channels they keep returning to: a Recents group of channels watched lately on each device, iPhone, iPad and Mac reopening on the same tab, group and channel, every device reopening on the movie or series page when that was watched last, and Apple TV swipes for the previous channel and for Recents.

## Requirements

### Requirement: Recents keep the newest first, each channel once
The system SHALL keep Recents as at most 20 channels, newest first, each channel once, moving a channel watched again to the top.

#### Scenario: A full list
- **GIVEN** a full Recents list of 20 channels
- **WHEN** the user watches a channel already in the list, and then one that is not
- **THEN** the first moves to the top without a duplicate, the second goes on top and the oldest falls off, and the list never holds more than 20

#### Scenario: Damaged stored data
- **GIVEN** stored recents that cannot be read
- **WHEN** Antuna starts
- **THEN** it starts with empty recents and no restore, without an error

#### Scenario: The paid unlock lapses
- **GIVEN** recents on a device
- **WHEN** the paid unlock lapses and later returns
- **THEN** the recents are kept and come back

### Requirement: A channel counts as watched after ten seconds
The system SHALL add a channel to Recents only after it has played without interruption for ten seconds.

#### Scenario: Ten seconds of playback
- **GIVEN** the user has tuned to a channel
- **WHEN** it plays without interruption for ten seconds
- **THEN** it appears at the top of Recents

#### Scenario: Interrupted before ten seconds
- **GIVEN** the user has tuned to a channel
- **WHEN** they switch channel, play a movie, leave the app, or the stream stalls before ten seconds
- **THEN** it does not count until it plays ten more uninterrupted seconds

### Requirement: Deleting a source clears its channels
The system SHALL remove a deleted source's channels from Recents and from what is restored at launch, whether the source was deleted on this device or another.

#### Scenario: A source is deleted
- **GIVEN** recents and a saved session that include channels from a source
- **WHEN** that source is deleted, on this device or on another one through iCloud
- **THEN** its channels leave Recents, its channel is no longer restored at launch, a group from that source is no longer restored, and channels from other sources are untouched

### Requirement: Recents sits between Favorites and All channels
The system SHALL show Recents after Favorites and before All channels on every device, listing only channels that still exist, and SHALL hide it when there is nothing to list.

#### Scenario: Recents in the group list
- **GIVEN** the user has watched at least one channel that still exists in a loaded source
- **WHEN** they look at the groups on iPhone, iPad, Mac or in the Apple TV channel overlay
- **THEN** Recents appears after Favorites and before All channels, lists only channels that still exist, newest first

#### Scenario: Nothing to list
- **GIVEN** no watched channel that still exists in a loaded source
- **WHEN** the user looks at the groups
- **THEN** Recents is not shown at all

#### Scenario: A channel changes identity
- **GIVEN** a channel in Recents whose provider changes its identity, or two channels sharing one identity in one source
- **WHEN** the catalogue loads
- **THEN** that channel is not listed in Recents

#### Scenario: Spoken label
- **GIVEN** VoiceOver is on
- **WHEN** focus reaches the Recents group
- **THEN** it reads "Recents, n channels"

### Requirement: The list holds still while you use it
The system SHALL keep the rows of an open Recents list in their order while the user plays from it, and reorder only the next time it opens.

#### Scenario: Play from Recents
- **GIVEN** the Recents list is on screen
- **WHEN** the user plays a channel from it and keeps watching past ten seconds
- **THEN** the rows stay in the order they had, with the new channel highlighted
- **AND** the next time Recents is opened, that channel is on top

### Requirement: Playing from Recents keeps your group on Apple TV
The system SHALL keep the user's current group on Apple TV when they play a channel from Recents.

#### Scenario: Play from Recents in the overlay
- **GIVEN** the user was in group G on Apple TV and opens Recents in the channel overlay
- **WHEN** they play a channel from Recents
- **THEN** G stays the current group, so swiping up and down in full screen still steps through G

### Requirement: Reopen on the same tab and group
The system SHALL reopen iPhone, iPad and Mac on the tab and Live group the user last had open, unless the last watch was a movie or an episode, which opens that title's section and page instead.

#### Scenario: Reopen the app
- **GIVEN** the user last had a tab and a channel group open on iPhone, iPad or Mac, and last watched a channel or nothing
- **WHEN** they open Antuna again
- **THEN** the same tab is shown, and Live shows the same group

#### Scenario: Last watched a title
- **GIVEN** the user last had Live open but last watched a movie from Search
- **WHEN** they open Antuna again
- **THEN** Movies opens with the movie's page, and Live still shows the same group when they go to it

#### Scenario: A tab that is not restored
- **GIVEN** the user was last on Search or Settings, or on Movies or Series with no source that has them
- **WHEN** they open Antuna again
- **THEN** Antuna opens on Live

#### Scenario: The group is gone or still loading
- **GIVEN** the restored group no longer exists, or its source is still loading
- **WHEN** Live opens
- **THEN** All channels shows, and a group that arrives later is selected unless the user picked one meanwhile

#### Scenario: The group disappears while on screen
- **GIVEN** Live on screen with a group selected
- **WHEN** that group disappears
- **THEN** All channels is shown and the playing channel carries on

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

### Requirement: Restore survives the system closing the app
The system SHALL restore the tab, group and channel after the system has closed Antuna in the background, as after a normal quit.

#### Scenario: Closed in the background
- **GIVEN** the user was watching a channel in a group with another tab open
- **WHEN** the system closes Antuna in the background and the user opens it again
- **THEN** the tab, the group and the channel come back

### Requirement: Swipe left for the previous channel
The system SHALL play the most recent other channel in Recents when the user swipes left during full-screen playback on Apple TV.

#### Scenario: Swipe left
- **GIVEN** full-screen playback on Apple TV with nothing else on screen and at least one other channel in Recents
- **WHEN** the user swipes left
- **THEN** the most recent other channel plays and its name shows in the zap bar
- **AND** swiping left again goes back

#### Scenario: No other channel
- **GIVEN** full-screen playback on Apple TV with no other channel in Recents
- **WHEN** the user swipes left
- **THEN** nothing happens

### Requirement: Swipe right opens the channel list on Recents
The system SHALL open the channel overlay on Recents, with its first row highlighted, when the user swipes right during full-screen playback on Apple TV.

#### Scenario: Swipe right
- **GIVEN** full-screen playback on Apple TV with nothing else on screen
- **WHEN** the user swipes right
- **THEN** the channel overlay opens with Recents selected and its first row highlighted, playback carries on, and the current group is unchanged

#### Scenario: No Recents
- **GIVEN** Recents is not shown
- **WHEN** the user swipes right
- **THEN** the overlay opens as usual

### Requirement: Links with passwords are never stored
The system SHALL never store a stream link in Recents or the session, SHALL keep no username or password from a stream link in Recents, the session or what is saved for launch, and SHALL add M3U channels to Recents and save them for restore like any other channel. A channel whose internal id still contains a stream link SHALL be neither added nor saved, with no error shown.

#### Scenario: An M3U channel
- **GIVEN** a channel from an M3U playlist whose links carry a username and password
- **WHEN** the user watches it for ten seconds
- **THEN** it is added to Recents and saved as the channel to restore, Recents holds no link, and none of these stored values holds the username or the password

#### Scenario: An M3U channel with a stream link in its id
- **GIVEN** a channel whose internal id (Antuna's own reference to the channel) still contains a stream link
- **WHEN** the user watches it
- **THEN** it is neither added to Recents nor saved as the channel to restore, and no error is shown

#### Scenario: Xtream channels
- **GIVEN** a channel from an Xtream source
- **WHEN** the user watches it for ten seconds
- **THEN** it is added to Recents and saved as the channel to restore

### Requirement: The last channel does not wait for bookkeeping
The system SHALL tune the restored channel as soon as its source's channels are loaded, before it records which channels the device has seen, on every platform. The New group SHALL show what that record finds once it is written.

#### Scenario: A very large source at launch
- **GIVEN** the last channel belongs to a source with 50 000 channels
- **WHEN** the app launches and the source loads
- **THEN** the channel starts without waiting for the seen-channel record to be read or written

#### Scenario: New channels after the record
- **GIVEN** a source that gained channels since its last load
- **WHEN** it loads and the record is written
- **THEN** the New group shows the gained channels, as before

### Requirement: The last channel starts before its source loads
The system SHALL tune the last channel at launch from what the device saved of it, without waiting for its source's channel list, on iPhone, iPad, Mac and Apple TV, when the channel came from an Xtream source, an M3U playlist, an imported playlist file or a Channels DVR server and its source's login is on the device. The channel list and the guide SHALL load as they do without it.

#### Scenario: A large source at launch
- **GIVEN** the last channel belongs to an Xtream source whose channel list takes 20 seconds to download
- **WHEN** the user opens Antuna and Live shows, or Apple TV reaches full screen
- **THEN** the channel starts tuning before the list has loaded, and the list and the guide load behind it

#### Scenario: A source whose channels are not saved
- **GIVEN** the last channel belongs to a Stalker portal or a Jellyfin server
- **WHEN** the user opens Antuna
- **THEN** the channel plays once its source has loaded, as before

#### Scenario: The login is not on this device
- **GIVEN** the last channel's source is waiting for its login to sync
- **WHEN** the user opens Antuna
- **THEN** nothing is tuned from what was saved, and the channel plays once its source loads

#### Scenario: Another channel picked first
- **GIVEN** the saved channel started at launch
- **WHEN** the user picks another channel before the list arrives
- **THEN** the picked channel plays, and the list arriving changes nothing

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

### Requirement: What is saved for launch holds no login
The system SHALL save the channel for launch only on this device, per profile, outside iCloud and device backups, with every username and password taken out of its links, and SHALL put them back at launch from where the app keeps the source's login. A channel whose link keeps a part the app cannot take out SHALL not be saved, with no error shown.

#### Scenario: An Xtream channel
- **GIVEN** a channel from an Xtream source with username alice and password s3cr3t
- **WHEN** its stream loads and the device saves it for launch
- **THEN** nothing saved holds alice or s3cr3t, and at the next launch the link with both is rebuilt from the Keychain

#### Scenario: An M3U channel with a login in its links
- **GIVEN** a playlist link with a username and password whose channel links carry the same login
- **WHEN** the channel is saved for launch
- **THEN** nothing saved holds the username or the password

#### Scenario: A link the app cannot clean
- **GIVEN** a channel link with a login before the host, or a query value named like a token or a password that is not the source's login
- **WHEN** its stream loads
- **THEN** it is not saved for launch, no error shows, and at the next launch it plays once its source loads

#### Scenario: The password changed
- **GIVEN** the source's password was changed on another device and the new one synced
- **WHEN** the user opens Antuna
- **THEN** the saved channel is tuned with the new password

#### Scenario: A deleted source or profile
- **GIVEN** a channel saved for launch
- **WHEN** its source or its profile is deleted
- **THEN** it is no longer saved and is not tuned at the next launch

### Requirement: Reopen on the title watched last
The system SHALL open the page of the movie or series the current profile watched last on this device when the app launches and that watch was a movie or an episode: in Movies or Series on iPhone, iPad and Mac, and after the "Who's watching?" screen on Apple TV. The page SHALL show a series on the season of the episode watched last, offer Resume as the page does when opened by hand, and start nothing. Back SHALL go to the section's rows.

#### Scenario: An episode stopped part-way on iPhone
- **GIVEN** the user stopped Harbor Watch Season 1 Episode 1 part-way on an iPhone and watched nothing after it
- **WHEN** they open Antuna on that iPhone
- **THEN** Series opens with Harbor Watch's page on Season 1, Play reads "Resume S1 E1" with its progress bar, and nothing plays

#### Scenario: A movie on Apple TV
- **GIVEN** Dad stopped a movie part-way on this Apple TV and watched nothing after it
- **WHEN** Dad is chosen at launch
- **THEN** Movies opens with the movie's page, Resume has focus with its progress bar, and no channel plays full screen

#### Scenario: Back from the page
- **GIVEN** the app opened on a title's page at launch
- **WHEN** the user goes back with Menu, the back button, an edge swipe or Escape
- **THEN** the section shows its rows, as after closing a page opened from the banner

#### Scenario: A finished episode
- **GIVEN** the episode watched last was played to the end and the next one is in the following season
- **WHEN** the app opens on the series' page
- **THEN** the season of the finished episode shows, and Play names the next episode as it does when the user comes back from playback

#### Scenario: Another profile
- **GIVEN** Dad last watched a movie on this Apple TV and Kids last watched a channel
- **WHEN** Kids is chosen at launch
- **THEN** Kids' channel plays full screen and Dad's movie page does not open

### Requirement: A title that cannot open gives way
The system SHALL open no title page at launch, and launch as it would without one, when the title is gone, its source fails, its section has not listed it within 10 seconds, or the user opened something else first. A launch screen other than Live, onboarding's Browse movies and a Top Shelf link SHALL each win over the title.

#### Scenario: The title is gone
- **GIVEN** the title watched last is no longer in its source, or its source failed, is offline or is waiting for its login
- **WHEN** the user opens Antuna
- **THEN** no page opens; iPhone, iPad and Mac show the section, and Apple TV plays the last channel, or the first channel of the first source to load

#### Scenario: A slow source
- **GIVEN** the section has not listed the title 10 seconds after launch
- **WHEN** the title's source finishes later
- **THEN** no page opens, and on Apple TV the last channel has started as it does without a title

#### Scenario: The user moves on first
- **GIVEN** the app is waiting for the section to list the title
- **WHEN** the user opens another tab or another page before it arrives
- **THEN** the title's page does not open

#### Scenario: Another launch screen
- **GIVEN** the launch screen in Preferences is the Guide or Movies, or onboarding's Browse movies or a Top Shelf link opened the app
- **WHEN** the app launches
- **THEN** that screen or link wins and no title page opens

### Requirement: What was watched last
The system SHALL keep, for each profile on each device, whether a live channel or a movie or episode was watched last: a channel once it counts as watched after ten seconds, a movie or episode once it starts playing. It SHALL keep only which source, title and episode, never a stream link or login, SHALL never sync it, and SHALL forget it when its source is deleted on this device or another one.

#### Scenario: A movie, then a channel
- **GIVEN** the user played a movie and then watched a channel
- **WHEN** the channel has played for ten seconds and the user opens Antuna again later
- **THEN** the launch is the one for a channel; before those ten seconds it is the one for the movie

#### Scenario: Things that do not count
- **GIVEN** a trailer, a multi-view tile, the Guide's small picture, or a channel loaded behind a title page at launch
- **WHEN** it plays or loads
- **THEN** what was watched last does not change

#### Scenario: An episode from Up next
- **GIVEN** an episode started from the title page and the next one started from Up next
- **WHEN** the user opens Antuna again
- **THEN** the series page shows the season of the episode that started last

#### Scenario: Nothing kept or damaged
- **GIVEN** nothing kept yet, or a kept value that cannot be read
- **WHEN** the user opens Antuna
- **THEN** it launches as for a channel, without an error

#### Scenario: The source is deleted
- **GIVEN** a profile last watched a title from a source
- **WHEN** that source is deleted, here or on another device
- **THEN** the title is forgotten and the next launch is the one for a channel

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
