# Proposal

## Why

> As a viewer watching live TV from an Xtream provider, I want a stall to pass without a reconnect, and a reconnect to pick up where I was, so the channel never shows me again what I just watched.

On the owner's device, live TV from an Xtream provider lagged for a moment, showed "Försök 1 av 8", and came back earlier than where it stopped. The owner's line is 10 Gbit/s, so the provider is the slow part. Xtream live channels are raw MPEG-TS and play on the FFmpeg path, through the live buffer.

Two faults on that path add up to the bug:

- A stall never recovers on its own. The engine marks buffering but leaves the clock running, so when the provider sends again at the channel's own pace every frame arrives behind the clock. Buffering only ends when the stream catches up with the clock, which a provider sending at real time never does. After 10 seconds the engine reconnects, though data was flowing all along. A test against a provider that pauses 2 seconds stays in buffering until the stream ends.
- A reconnect plays the new connection from its first keyframe. A provider that starts a new connection with the last seconds it holds of the channel, as restreaming panels can, sends pictures the viewer already saw, so playback jumps back. The live buffer has the same fault where a run jumps to live across the gap a drop left. When recording had given up after 8 failed reconnects, a reconnect read the last part recorded before the drop again.

## What Changes

- Buffering stops the clock at the last frame queued and starts it again from there once a second of the stream is queued. A short stall holds the picture and plays on in step, with no new connection.
- A live reconnect remembers the last moment shown in the stream's own times, and the new run drops what comes up to it and starts at the next keyframe. A new connection that starts more than two minutes earlier, or later, is on another timeline and plays as it comes. A skip that has not reached the moment after four seconds plays what comes.
- The jump to live at a gap in the buffer skips the same way.
- A new connection that sends nothing past the moment shown and closes is a stream that stopped sending, so the next attempt follows instead of failing as unreadable. That attempt plays what comes, for a channel that starts a short loop over on each connection.
- A reconnect after the buffer stopped recording records again after a gap, and the run at live reads the new bytes.
- The old recorder stops before the gap is marked, so none of its bytes land after the gap.

Out of scope: Apple's player for HLS, which starts a live playlist near its end on each reconnect; pausing live without the buffer, which opens the channel again at what is on air; the stall budget of 10 seconds and the 8 attempts, which stay as they are now that a short stall no longer leads to a reconnect.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `playback-engine`: "A dropped channel reconnects" holds and resumes a short stall and gains "A provider that pauses and goes on at its usual pace". New "A reconnect never goes back".

## Impact

- Platforms: iPhone, iPad, Mac and Apple TV, which share the FFmpeg path.
- Code: `DemuxEngine` (`tick`, `play`, `dropped`, `reopen`, `shownStreamTime`), `DemuxEngine+Timeshift` (`seekToLive(after:)`, `timeshiftSource`), `DemuxRun` (`resumeAfter`, `shift`), the new `ShownSkip`, `TimeshiftRecorder`, and `TimeshiftBuffer.resume()` in AntennaCore. `FixtureServer` gains paced live-channel answers with a pause and with a cut.
- Depends on `timeshift-catch-up-and-start-over` and the live timeline, both archived.
