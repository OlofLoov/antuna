# Proposal

## Why

> As a viewer skipping or fast-forwarding through a movie or episode, I want every press to count and the picture to keep up with the bar, so I land where I meant to.

The owner, testing on devices on 2026-12-27:

- "with the forward play/backward play sometimes it's not actually fast forwarding as expected."
- "sometimes I also need to wait before I can fast forward or just skip +10s, if I wait 2s I can +10s then I need to wait 2s again.. its some buffering or smth"

Reading the code on main found these causes, most likely first:

1. On the FFmpeg path a scan move reopens the film at the keyframe before the time and decodes hidden pictures up to it. The engine reports the move done once the first picture is queued, while the decoder is still working through the hidden ones. The next move, half a second later, flushes them, so on files with keyframes far apart the picture never changes while the badge and the time run on.
2. The time on the bar during a scan is the wall clock times the speed, not the picture shown. Playing from the scan starts at a time the viewer never saw.
3. Each skip starts its own seek. Skips pressed while one is on its way race each other, and on the FFmpeg path every one of them reopens the film. A reopen right after a close uses the channel-switch retry, which waits a second before each new try.
4. On Apple TV a finger resting on the touch surface while paused starts a slide target, and a hold of left or right then does nothing because a target is set.
5. A scan or skip while the title is still loading or reconnecting pauses the engine, which on Apple's player closes the stream, so the skip says "This stream can't skip". On the FFmpeg path a seek after that pause leaves the engine set to reopen the film on play, which jumps back to where it was loaded.
6. A failed move counts as landed: the FFmpeg engine swallows the failure and Apple's player ignores whether its seek finished.
7. On Apple's player a reconnect after a drop plays even when the viewer had paused.
8. Holding forward 10 or back 10 on iPhone, iPad or Mac for more than about 2 seconds counts the release as a tap, which steps the scan's speed.

## What Changes

- Skips pressed while a move is on its way add up: three presses of forward 10 make one move of 30 seconds, and the bar shows the new time at once. No press is dropped. Skips pressed while the title loads or reconnects wait for it and then move once.
- A move on the FFmpeg path within what the film has read ahead opens no new connection, and a reopen for a move does not wait the channel-switch retry delay.
- A scan move lands on a keyframe on both engines and counts as done once its picture shows. The next move waits for that. The bar shows the time of the picture on screen, and play, select or Space plays from it. Skips, drags and the final move keep landing on the exact time.
- A scan does not start while the title loads, reconnects or failed. A move that fails ends the scan and the error shows, instead of the scan running on over a frozen picture.
- On Apple's player a seek that did not finish is not counted as landed, and a reconnect keeps the title paused when the viewer paused it.
- On Apple TV a hold of left or right while a slide target shows from the same touch drops the target and scans.
- On iPhone, iPad and Mac the release of a long hold of forward 10 or back 10 is never also a tap.

Out of scope: a real playback rate for scanning, trick-play thumbnails, scanning live TV (the timeshift buffer has its own scan), and changing how far a skip goes.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `player-controls-and-playback-errors`: "Move around in a movie or episode" adds skips in a row and skips while the title loads; "Fast-forward and rewind in a movie or episode" says the bar shows the picture on screen, and adds slow servers, failed moves, the slide on Apple TV and long holds.

## Impact

- Platforms: iPhone, iPad, Mac and Apple TV, which share `TitleTransport`, both engines and `HoldButton`.
- Code: `PlaybackEngine` gains a keyframe move with a default for engines that have none; `RoutedEngine`, `DemuxEngine` and `AVPlayerEngine` implement it. `TitleScan` and `TitleTransport` in the scan and skip paths, `ShelfPlayback.seek`, `HeldPress`, `HoldButton`, `TitleRemote`, `RetryPolicy`.
- Boards: none change. The bar looks the same; only the time it shows during a scan and when moves happen change.
- Depends on nothing open.
