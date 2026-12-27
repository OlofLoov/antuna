# Design

Boards: `TV-Title-Player-Scan`, `iPhone-Title-Player-Scan`, `TV-Title-Player-Transport`, `iPhone-Title-Player-Transport` and `iPad-Title-Player-Transport`, under `openspec/specs/design-system/boards/`. None changes: the badge, the bar and the buttons look the same. What changes is which time the bar shows during a scan and when the moves behind it happen. Design-system requirements followed are those the scan change followed (`playback-glyphs-keep-their-meaning`, `progress-runs-in-the-reading-direction`, `accessibility-identifiers-follow-the-board`).

## Decisions

### 1. Scan moves land on a keyframe

Options:

- **A second move call on `PlaybackEngine` that lands on the keyframe at or before the time and returns once that picture shows, with its time** (chosen). `seekToKeyframe(near:)` has a default that makes an exact move and returns the time asked, so test and UI-testing engines need nothing. `RoutedEngine` passes it to the engine playing. On the FFmpeg path the run opens at the keyframe the demuxer seeks to, with no target, so nothing is decoded hidden and no sound is waited for, then waits until the video renderer shows a new picture (`displayedPixelBuffer()` differs from the one before the move) or a second has passed. A renderer that showed nothing before the move, as one off screen, is not waited for. The tests run without a screen, so they check the run (no hidden pictures, the first picture is the keyframe and decodes clean) and the landing times; the wait for the picture on screen is checked only on a device. On Apple's player it seeks with `toleranceBefore` infinite and `toleranceAfter` zero and returns the item's time.
- Keep the exact seek for every move, as the scan change decided (its decision 3 left this as the next step). On files with keyframes 10 seconds apart each move decodes up to 10 seconds of hidden pictures; the next move flushed them before the picture showed, so the owner saw the badge run over a frozen picture.
- A flag on `PlaybackOptions` or on `seek(to:)`. `PlaybackOptions` belongs to a load, and a new argument on `seek(to:)` changes every engine and test double.

Skips, drags, the final move of a scan and Menu keep the exact seek (`skip-lands-on-the-asked-time`).

### 2. The bar shows the picture, the pace follows landings

`TitleScan` keeps its wall-clock time as the time to ask for next, and a second time, `shown`, the time of the last picture that landed. The bar shows `shown`, and play, select or Space plays from it, so "plays from the time the bar shows" stays true and is the picture the viewer saw. The next move starts no sooner than `TitleScan.moveEvery` (500 ms) after the last one landed, instead of after it started, so each picture stays at least half a second. A slow server lowers the picture rate and the bar moves in larger steps; it never runs ahead of the picture. The end and the start still stop the scan by the asked time, so a scan at 4× toward the end finishes the film as before.

### 3. Skips add up, one move in flight

Options:

- **One move in flight in `TitleTransport`, later presses add to a pending target** (chosen). A press while a move is on its way sets `pending` from the pending time (the bar shows it at once) and remembers it as the next move. When the move returns, the transport makes one move to the latest pending time. Five presses of forward 10 make at most two moves, 10 and then 40 more. A press while the title loads or reconnects is held the same way and sent once the state is playing, paused, buffering or ended.
- Leave it to the engines. Each skip reopened the FFmpeg film and the reopens cancelled each other; on Apple's player each seek cancelled the one before. Both did work for presses the viewer had already moved past.

A skip that a server refuses clears what is pending and says "This stream can't skip" as before.

### 4. Reopens for a move

A move within what a film has read ahead already starts its run from the ring with no connection (`films-read-ahead-to-disk`); a test now holds that for a run of scan-paced moves. A move that does need a connection used the channel-switch retry (`RetryPolicy.tuneAfterSwitch`, a second before each new try) because the run it replaced had just closed. Moves now use `RetryPolicy.seek`: 250 ms and 500 ms waits, with the switch policy's one extra try for a refusal or a timeout, since a one-connection provider can still hold the connection just closed.

### 5. When a scan or skip may start

`beginScan` starts only while the state is playing, paused or buffering. Pausing a loading or reconnecting stream closes it on both engines, which is why a scan there said the stream cannot skip. Skips wait as in decision 3. A failed title does neither.

On the FFmpeg path a pause during loading or reconnecting sets the engine to reopen on play. A move that opens the film clears that, so play resumes at the move instead of reopening at the load's start time. On Apple's player a move with no stream open after such a pause moves the start time the next open uses, and reports it as the position.

### 6. Failed moves

- FFmpeg: an exact move that fails sets the failed state as before. A keyframe move also throws the failure, so the scan ends at once.
- Apple's player: `seek` reads whether the seek finished. One that did not, because another seek replaced it, throws `CancellationError`; `ShelfPlayback.seek` treats that as moved, with nothing to say.
- `TitleTransport` ends a scan when the state turns failed, and on a keyframe move that reports a failure, without saying the stream cannot skip; the error with Try again is already on screen.
- A reconnect on Apple's player plays only when the viewer wants play; otherwise it stays paused.

### 7. Holds

- Apple TV: a long press of left or right sets no target of its own, but the pan recognizer runs alongside it, so a finger resting on the surface while paused set a target and the hold then did nothing. `beginScan` now drops a target set by a slide that is still under the finger, then scans. A target from a touch that has ended stays, and a hold then does nothing, as before; clicks move it and select plays from it.
- iPhone, iPad and Mac: `HeldPress` counted a release as the hold's only within 1.5 seconds of the hold starting. `HeldPress(remembersUntilRelease: true)`, used by `HoldButton`, keeps the mark until the click that ends the press, however long the hold. The Apple TV select hold for live keeps the window, since its press ends in a play/pause the window was sized for.

## Identifiers

- AntennaCore: `PlaybackEngine.seekToKeyframe(near:)` and its default; `RoutedEngine.seekToKeyframe(near:)`; `TitleScan.shown`, `TitleScan.moveLanded(showing:at:)`; `RetryPolicy.seek`; `HeldPress.init(remembersUntilRelease:)`.
- AntennaDemux: `DemuxEngine.seekToKeyframe(near:)`, `DemuxEngine.shownWait`; `DemuxRun.start(…, landsOnKeyframe:)`.
- App: `AVPlayerEngine.seekToKeyframe(near:)`; `ShelfPlayback.scanMove(to:)` and `seek(to:)` in `ShelfPlayback+Moves.swift`; `TitleTransport.Moved`, `canMove`, `canScan` in `TitleTransport+Shown.swift`; `Dependencies.scanMove`.
- Tests: `DemuxScanTests` (AntennaDemux), `TitleTransportSkipTests`, additions to `TitleTransportScanTests`, `AVPlayerEnginePauseTests`, `HeldPressTests`.
