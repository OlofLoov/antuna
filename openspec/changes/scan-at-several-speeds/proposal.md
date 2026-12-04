# Proposal

## Why

> As a movie and series watcher, I want to hold the remote's right side and watch the film run past at 2, 3 or 4 times speed, so I can find the scene I want without guessing a time and jumping there.

Today a movie or episode moves by 10-second skips, a drag of the scrubber on iPhone, iPad and Mac, or a slide while paused on Apple TV. Skips are too small to cross a long scene and a drag or a slide jumps blind: the picture stays put until the viewer lets go. Apple's own player and most streaming apps fast-forward and rewind while showing the picture. Afterwards the viewer can hold right on the Siri Remote, or long-press forward 10 on iPhone, iPad and Mac, see the film move at 2× with the picture updating, step up to 3× and 4× or back into rewind, and play from where it is or go back to where they started.

## What Changes

- Fast-forward and rewind at 2×, 3× and 4× in a movie or episode on every platform. There is no 1× rewind.
- Apple TV: holding right starts fast-forward at 2×, holding left starts rewind at 2×. While scanning, each click right steps the speed one notch toward 4× forward and each click left one notch toward 4× back, passing from 2× forward straight to 2× back. Select or play/pause plays from where the scan is; Menu goes back to where it began. Plain clicks when not scanning still skip 10 seconds.
- iPhone, iPad and Mac: a long press on back 10 or forward 10 starts the scan; a tap on either while scanning steps the speed; play plays from there. With a keyboard, Shift-Left Arrow and Shift-Right Arrow rewind and fast-forward, listed in the Playback menu as Rewind and Fast Forward on iPad and Mac. Escape goes back to where the scan began. VoiceOver offers Rewind and Fast Forward as actions on the skip buttons.
- While scanning the time on the bar runs at the speed, a badge shows the speed and the direction, the controls stay up, there is no sound and the picture updates up to twice a second as the player lands on each new place.
- The scan stops at the start, where the film plays from the beginning, and at the end, which finishes the film as a skip past the end does.
- A title whose server cannot skip refuses a scan with "This stream can't skip", as for skips.
- A scan counts as input for "Still watching?", and the Next episode button and the Up next card stay away while it runs.
- The Apple TV remote hints in the movie player name holding left or right, and while scanning list click left or right to change speed, click to play from here and Back to cancel.

Out of scope: live TV and its timeshift controls; true playback-rate changes with sound; trailers, which have no controls; thumbnails on the scrubber; speeds above 4×.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `player-controls-and-playback-errors`: adds "Fast-forward and rewind in a movie or episode".
- `keyboard-commands`: adds "Fast-forward and rewind from the keyboard".
- `control-hints`: "Each screen lists its own actions" gains a scenario for fast-forward and rewind in the movie player.

## Impact

- Platforms: iPhone, iPad, Mac and Apple TV.
- Code: a scan model in AntennaCore next to `TitleTimeline`; `TitleTransport`, the Apple TV remote recognizers in `TitleRemote`, the transport components, the movie player's touch and key layer, the Playback menu and `KeyCommand`; remote hints in `ControlHints`.
- Boards: new `TV-Title-Player-Scan` and `iPhone-Title-Player-Scan`; notes on the existing transport boards.
- Depends on the frame-accurate film seek on the FFmpeg path (`skip-lands-on-the-asked-time`, archived) and on `AVPlayerEngine.seek`. Nothing open blocks it.
