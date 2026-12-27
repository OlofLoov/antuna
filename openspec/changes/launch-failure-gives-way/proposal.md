# Proposal

## Why

> As a viewer whose last channel has stopped working, I want Antuna to open on my channels, not on an error, so I can pick something else.

The owner, on 2026-12-27: "if a channel is not working when opening the app it would be nicer to just be presented with a different view than an error directly."

At launch Antuna plays the last channel by itself. A failed stream does not replace the stored last channel, so a channel the provider dropped fails on every launch, and the first thing on screen is the full error. Nobody asked for that channel this time; the app picked it.

## What Changes

- When the channel the app tuned at launch fails before it ever played, and before the user did anything, the error waits and the channels come first:
  - iPhone, iPad and Mac: the picture area shows the channel's logo and name, muted, on the dark ground. A banner above the list says "Sport One isn't responding" with Try again and a close button. The channel stays highlighted in the list. Touching the picture or closing the banner shows the full error.
  - iPhone held sideways stays out of full screen until the channel plays.
  - Apple TV, with Live in front and nothing open over it: the channel overlay opens by itself on the last group with the failed channel highlighted, over the dark ground, and a line says "Sport One isn't responding. Select it to try again." Select on it loads it again. Menu closes the overlay and shows the full error with Try again focused.
- Only failures about the channel go quiet: not found, busy, server error, other refusals, time out, stopped sending, unreadable, unreachable, secure connection failed, a format the device cannot decode, no decoder free. Offline, a login missing on this device and a login the provider refused show the error at once, since the user has to act on them.
- The quiet ends when the channel plays or the user picks a channel, tries again, changes channel or touches the picture. No timer. A channel that played and then dropped reconnects and fails as today.
- When the fresh list re-tunes the failed channel, the re-tune stays quiet; once it plays, the banner or the line goes.

Out of scope: changing which channel is stored as the last one, a failure after the user tuned a channel, multi-view tiles, and launch on Apple TV with a title page open, which keeps today's error behind the page.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `session-restore-and-recently-watched`: new requirement "A channel that fails at launch gives way to the list"; a scenario each in "The last channel plays again" and "The fresh list decides".
- `tvos-shell`: "Back to the last channel on launch" gains the failing case.
- `player-controls-and-playback-errors`: "A failed stream says what went wrong" names the launch exception.
- `tv-channel-overlay`: "Select on the playing channel does not restart it" gains the scenario for the channel that failed at launch.
- `live-tv-on-iphone-ipad-mac`: "Sideways on iPhone fills the screen" waits for a launch channel that failed.

## Impact

- Platforms: iPhone, iPad, Mac and Apple TV.
- Code: `PlaybackFailure` in AntennaCore; `PlayerModel`, `LiveModel`, `LivePicture`, `LiveStatus`, `LiveListColumn`, `RootView`, `BrowseStates`; `ShellModel`, `ShellScreen`, `ChannelOverlayView`, `ChannelOverlay`. Three new strings in each language.
- Boards: new `iPhone-Launch-NotResponding`, `iPad-Launch-NotResponding` and `TV-Overlay-NotResponding`.
- UI tests: `PlayerErrorTVUITests` reached the error through the launch tune and now presses Menu first.
- Depends on nothing open.
