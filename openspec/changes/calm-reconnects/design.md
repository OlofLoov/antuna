# Design

Boards: `TV-Player-Buffering` and the new `TV-Player-Reconnecting`, under `openspec/specs/design-system/boards/`. The reconnecting board is the buffering board with the line "Connection lost. Reconnecting…" under the ring. iPhone, iPad and Mac use the same view at the compact size, as for buffering, and have no board of their own. Design-system requirements followed: the player status sizes (64 pt ring and 26 pt line on Apple TV), muted text for the line, and "Visual changes update the boards in the same change".

## What was checked

On the FFmpeg path, `sparse-keyframes.mkv` (24 s) served with byte ranges, the first answer sending 100 000 bytes and then holding the connection open:

- Every later request held open with nothing sent: playing until 8.2 s, buffering for 7.5 s, then attempts 1 to 8, each failing on the 8 second connect timeout, and the error at 135 s.
- Later requests served normally from 25 s on: attempt 1 reopened the film and it played to its end. Before the fix the reopened run started at the time the film was opened at.
- At the stall the last sound queued was at 7.92 s and the last picture at 8.08 s. The clock ran past 7.92 s and the audio output was never taken off the clock, so the sound stops a moment before the picture and both come back together.

## Decisions

### 1. Where a film resumes after a drop

Options:

- **The time on screen when it dropped, through the same reopen a skip uses** (chosen). The engine notes the earlier of the clock and the last picture queued, counted from the film's start, and reopens with that as the start time and the film's own origin, so positions read the same after the reconnect.
- The byte offset the bytes stopped at. FFmpeg cannot start a run mid-cluster, and the time is what the user sees.
- Leave it to the read-ahead and byte source, which already reopen a dropped connection at the byte they stopped at. They do, but a stall over 10 seconds still releases the run, and the new run started at the load's saved time.

A film whose server cannot skip starts over, as after a pause (`films-start-where-you-left-off-skip-and-end`).

### 2. How long a dead connection is tried

Options:

- **A minute from the drop with no play, on top of the 8 attempts** (chosen). `ReconnectBudget` notes the drop that starts a wait and refuses the next attempt once `RetryPolicy.reconnectWindow` (60 s) has passed without `playing(at:)`. Both engines get it.
- Fewer attempts or shorter waits. That gives up sooner on a provider that refuses quickly, where today's 45 seconds of tries cost little.
- A timer in the player model that fails the screen on its own. The engine would keep trying behind an error, and two places would decide when a stream is lost.

On the FFmpeg path a reconnect that shows one picture and starves again no longer counts as play, so it cannot keep the minute open. Play counts when the clock runs with pictures ahead of it, including when buffering ends.

### 3. A reconnect on Apple's player that opens but does not play

`reopen` starts the stall watch after `play()`, and the watch fires for reconnecting as well as buffering. After `RetryPolicy.stallBudget` with no play it counts as a drop with `stoppedSendingData`. Before, the state stayed reconnecting once the item turned ready, because waiting to play is only watched after the stream played. The simulator cannot play a progressive MP4 from the test server, and an HLS item with no segments fails on the ready timeout before it turns ready, so no test reaches that state; the test added covers the HLS path that moves on.

### 4. What the screen shows

Options:

- **The buffering ring at once, the line after three seconds, no count** (chosen). The ring already means "waiting"; the line says why once the wait is long enough to need a reason. A slow-source line already on screen turns into the reconnect line at once, since the wait has already been long.
- The line at once. Most drops recover within a second or two, and a line that flashes and goes is noise.
- Keep the count. The owner found it alarming, and the number says nothing the viewer can act on.

`PlayerModel` keeps a `reconnecting` flag from the first `.reconnecting` state until the stream plays, pauses, ends, fails or is tuned. While it is set, `.loading` and `.buffering` leave the waiting state as it is, so the slow-source line never replaces the reconnect line.

## Identifiers

- `RetryPolicy.reconnectWindow`, `ReconnectBudget.dropped(_:at:)`
- `DemuxEngine.filmResume`, `DemuxEngine.shownFilmTime()`, `DemuxEngine.reopen(generation:)`
- `AVPlayerEngine.reopen(_:at:generation:)`, `AVPlayerEngine.startStallWatch()`
- `PlayerModel.Dependencies.reconnectLineDelay` (3 s), `PlayerWaiting.reconnecting(caption:)`
- `PlayerStatusText.reconnecting(_:)`: "Connection lost. Reconnecting…"
- Removed: `PlayerStatus.Reconnecting`, the `player.reconnecting` identifier, the string "Reconnecting… attempt %lld of %lld"
- Tests: `DemuxFilmDropTests`, `ReconnectBudgetTests`, `PlayerTextTests.reconnectLine`, `AVPlayerEngineRoutingTests.reconnectThatNeverPlays`, `PlayerModelTests`, `PlayerStatusUITests` and `PlayerTVUITests` (`testADroppedStreamShowsTheSpinnerThenTheReconnectLine`)
