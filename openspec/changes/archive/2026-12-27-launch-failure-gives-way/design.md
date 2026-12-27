# Design

Boards, under `openspec/specs/design-system/boards/`:

- `iPhone-Launch-NotResponding`: `iPhone-Banner` with the picture area at rest (the dark ground, the channel's logo tile and name at half strength) and the not-responding banner in the source banner's slot. The now-playing line under the picture stays, as it does over the error.
- `iPad-Launch-NotResponding`: `iPad-Banner` with the same picture and the banner above the list column's header.
- `TV-Overlay-NotResponding`: `TV-Overlay-New` over the dark ground instead of the video, the failed channel focused, and the line under the channel column's header.

Mac uses the iPad layout and board. Design-system requirements followed: muted text for the picture's name, the failure banner of `iPhone-Banner` and `iPad-Banner` reused as it is, channel rows share one anatomy, the overlay's scrim and column sizes, and "Visual changes update the boards in the same change". Not drawn: the banner and a source's failure banner together; they stack in the same slot, the source banner first.

## Decisions

### 1. Where the launch state lives

Options:

- **In `PlayerModel`, set by the screen that tunes at launch** (chosen). Both Live and the Apple TV shell send every tune, Try again and engine state through their `PlayerModel`, so it sees each event that ends the quiet. The screen calls `tunedAtLaunch()` after a launch tune; `tuned(_:)`, `retry()` and `.playing` clear it, and `endLaunchQuiet()` clears it on a touch, a close or Menu. `launchQuiet` is true while that flag is set and `failure` is about the channel.
- A flag in `LiveModel` and another in `ShellModel`. Each would need its own view of the engine's `.playing`, which `ShellModel` does not watch, and the two would drift.
- Clearing `failure` and keeping a separate "quiet failure". Focus, Try again, Play/pause as Try again and the error's text all read `failure`, and each would need a second path.

`failure` stays set throughout, so the error is ready the moment the quiet ends and nothing about it changes.

### 2. Which failures count as the channel's

`PlaybackFailure.isAboutTheChannel` in AntennaCore, so the list is tested with the type. Everything is the channel's except `offline`, `loginNotOnDevice` and `notAllowed`: each of those asks the user to do something (reconnect, wait for sync, sign in), and offline already loads again by itself when the connection returns. `secureConnectionFailed` counts as the channel's, like `unreachable`: it is a fault of the server behind that stream.

### 3. When it ends

No timer. The quiet lasts until the channel plays or the user acts. A timer would bring the error back at an arbitrary moment while the user reads the list. A re-tune by the fresh list (`reconcileLaunch`) keeps the flag when it was set, since the user still has not acted; a pick clears it, and on iPhone, iPad and Mac a pick also stops the reconcile as before.

### 4. iPhone, iPad and Mac

`LivePicture` draws `Browse.NotRespondingPicture` in place of the error while `launchQuiet` holds and the picture is not full screen. In full screen on iPad or Mac, which only the user can reach, the banner is out of sight, so the error shows. A tap on the resting picture ends the quiet. The banner is `Browse.FailureBanner` with its own identifier; Try again calls `PlayerModel.retry()`, which clears the flag and shows the spinner at once, and the close button ends the quiet. Sideways on iPhone, `RootView` counts no channel while `launchQuiet` holds and leaves full screen when it starts; once the channel plays it fills the screen again.

### 5. Apple TV

`ShellScreen` watches `ShellModel.launchFailureWaits` (quiet and no channels still pending). When it turns true, `ShellModel.showLaunchFailure()` opens the overlay when Live is the open tab with no picker, panel, sign-in or multi-view open, and otherwise ends the quiet so the error shows as before. The tab bar can hold the first highlight at launch, so a highlight in the bar does not stop it; the overlay takes the highlight, and moving it down from the bar onto the overlay does not count as the move that reloads a failed channel. A title page at launch is on another tab, so it falls in the second case. The overlay opens with `ChannelOverlayModel.open(_:playing:)`, the same call select on the picture uses, so it lands on the group last used with the failed channel highlighted. Select on that row goes through `pickFromOverlay`, which already loads a failed channel again. Menu closes the overlay, ends the quiet and moves focus to Try again. The user cannot open the overlay any other way while the channel is quiet: select on the picture and swipe right need the picture's focus holder, which a failure removes, and Channels sits on the error.

### 6. The UI test engine on Apple TV

The scripted engine behind `-ui-testing-shell` used to report playing when the shell called play on becoming active before the first load, and set up its timeshift buffer before a scripted failure, so a failing launch channel reported playing first. Real engines do neither. The scripted engine now ignores a play before the first load or during one, and fails before it touches the buffer.

## Identifiers

- `PlaybackFailure.isAboutTheChannel`
- `PlayerModel.tunedAtLaunch()`, `PlayerModel.endLaunchQuiet()`, `PlayerModel.launchQuiet`
- `ShellModel.launchFailureWaits`, `ShellModel.showLaunchFailure()`
- `Browse.NotRespondingPicture`, identifier `browse.player.notResponding`
- Banner `browse.banner.notResponding` with `.text`, `.retry`, `.dismiss`
- `ChannelOverlay.Notice`, identifier `overlay.notice`; `ChannelOverlayView.notice`
- Strings: "%@ isn't responding", "%@ isn't responding. Select it to try again.", and the resting picture's VoiceOver hint "Shows the error"
- `RootView`'s `SidewaysLive.fullScreen(from:to:)`
- Tests: `PlaybackFailureTests` in AntennaCore, `LiveLaunchFailureTests` (an extension of `LiveLaunchChannelTests`), `ShellLaunchChannelTests`, `PlayerErrorUITests.testALaunchChannelThatFailsGivesWayToTheList`, `PlayerErrorTVUITests.testALaunchChannelThatFailsOpensTheOverlay`
