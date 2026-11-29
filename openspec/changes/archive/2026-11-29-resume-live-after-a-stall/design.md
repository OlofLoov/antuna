# Design

No screen changes, so no board. The reconnect status line and the scrubber stay as they are.

## Decisions

### 1. Buffering stops the clock

The synchronizer follows the audio output, and its time ran on while the renderers were empty. Frames that came after a stall were late by the length of the stall, and `tick` only left buffering once the last frame queued was ahead of the clock again.

Options:

- **Stop the clock while buffering** (chosen). On entering buffering the engine sets the rate to 0 at the last frame queued. It sets the rate back to 1 at that time once `resumeAhead` (1 second) is queued past it, once the video renderer takes no more, or once the bytes ended with something still queued. A live channel ends up behind the provider's live by the length of its stalls, as with Apple's player. The buffer's "behind" text shows it, and back to live is one press away.
- Keep the clock and drop late frames until the stream catches up. A provider at real time never catches up, so this is the bug as it is.
- Jump the clock forward to the first frame after the stall. The picture skips what came late, and sound and picture have to agree on where to jump.

Only a stall counts: buffering entered from playing, with `starvedSince` set. Buffering while a film's skip opens a new run starts its clock from the run's first frame and plays once that frame is on screen, as loading does, so a skip forward or back never waits for `resumeAhead`. A skip, a move in the buffer and a start again clear `resumeAfter`, and a film never gets one.

`play()` during buffering sets `wantsPlay` and leaves the rate to `tick`. A stream whose bytes end while buffering is handled at once (end, buffer gap or drop) instead of after the 10 second budget.

### 2. Where a reconnect starts

`dropped` takes the moment on screen, the clock or the last picture queued when the clock ran past it, less the run's live timeline shift (`DemuxRun.shift`), so it is in the stream's own times. `resumeAfter` keeps it over the attempts and `load` clears it. `reopen` passes it to the new run for a live stream.

The new run drops packets with `ShownSkip` before they reach the live timeline:

- The first picture or sound packet decides. Later than `through`, or more than `reach` (120 s) before it, means another timeline or nothing to skip, and the run plays as before.
- Otherwise every packet up to `through` is dropped. The skip ends at the first picture keyframe after it, or the first sound packet after it on a stream with no picture.
- A skip still going after `patience` (4 s) ends, and the run plays what comes. A provider that resends the old part at real time would otherwise hold the picture until the 15 second first-frame timeout fails the reconnect.
- A run whose bytes end while it still skips fails as `stoppedSendingData`, which the drop policy retries, not `unreadable`, which it does not. It sets `DemuxRun.sentOnlyShown`, and `reopen` then clears `resumeAfter`, so the next attempt plays what comes. A provider that starts a short file over on each connection would otherwise use up the 8 attempts and fail, where it looped before.

Options considered: matching wall-clock dates of the buffer (the provider's burst arrives in a fraction of a second, so dates cannot tell old pictures from new), and comparing decoded pictures (costly, and broadcast loops repeat pictures). Stream times are what MPEG-TS gives for this; a 33-bit wrap during a drop falls outside `reach` and plays as it comes.

### 3. The live buffer

- The jump to live at a gap passes the moment on screen to the new run, as a reconnect does, through `seekToLive(after:)`. `seekToLive()` from the user passes nothing.
- `timeshiftSource` stops the old recorder before it marks the gap, and `TimeshiftRecorder` checks for a cancel before it records a read. Bytes the old connection delivered after the gap would have opened the new chunk with old pictures.
- When the recorder ran out of reconnects it called `finish()`, and a later reconnect by the engine recorded nothing while the run read the last chunk from before the drop. `TimeshiftBuffer.resume()` clears the finish after a gap, unless a write failed.

Behind live, a drop already plays on from the buffer while the recorder reconnects on its own. A test now holds it to that.

## Identifiers

- `DemuxEngine.resumeAhead`, `DemuxEngine.resumeAfter`, `DemuxEngine.shownStreamTime()`
- `DemuxRun.start(resumeAfter:)`, `DemuxRun.shift`, `DemuxRun.sentOnlyShown`, `PumpState.skip`, `PumpState.shift`
- `ShownSkip` with `reach`, `patience`, `drops(time:watched:ends:now:)`
- `TimeshiftBuffer.resume()`
- `FixtureServer.Behavior.pacedWithPause`, `.pacedCut`
