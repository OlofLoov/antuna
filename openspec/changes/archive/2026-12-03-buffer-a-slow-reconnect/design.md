# Design

No screen changes, so no board. The player already shows buffering and reconnecting from the engine's state.

## Root cause

CI run 46979439566 traced the engine in `bufferedReconnectAtLive` 16 times; 8 failed. In every failure the test server sent the channel at 22,000 to 27,000 bytes a second, logged as 20,000 bytes every 0.75 to 0.9 seconds, against the 40,000 the test asks for. channel.ts plays at about 32,900 bytes a second, so the provider was slower than the picture. `sendPaced` sent 4,000 bytes and then slept 100 ms, and on a loaded runner each step took 160 to 180 ms.

That slowness showed two things.

1. The engine stayed reconnecting (7 of the 8 failures). In run "resume 7" the skip ended and the run was ready at 5.48 s at 28.20 s; at 30.82 s the provider closed and the state was still reconnecting. `tick()` moves a starting run from loading or reconnecting to playing only while the clock is behind the last picture queued. The run started at the newest keyframe with nothing past it, and the slow provider never let the queue get ahead of the clock. Stall handling only runs once the state is playing or buffering, so nothing stopped the clock or counted the stall. When that connection closed, `recordingEnded` reconnected only the recorder, because the state was neither playing nor buffering, and the engine stayed on reconnecting for good. The same code reproduces locally with the provider at 22,000 bytes a second.
2. The start went back (1 of the 8, and 2 of the 9 failures in the earlier run 46973167928). In run "resume 9" the last frame shown was 4.52 s. In the four seconds a reconnect waits for the moment shown, the slow provider sent only up to 4.40 s, so the wait ran out and the run started at the next keyframe, 4.48 s. The requirement allows that after four seconds. With the provider at the rate the test asks for, it sends up to 5.48 s, the keyframe after any moment the first connection can show, in about 3.3 seconds.

Ruled out: the live buffer's reader, which starts at the first chunk after the gap in every trace; `ShownSkip`, which ended at the first keyframe past the moment shown whenever the wait had not run out; and the time the reconnect waits before connecting, under 0.3 s in every trace.

## Decisions

### 1. A starting run that starves is a stall

Options:

- **Stall from the first frame** (chosen). In loading, reconnecting, or buffering for a film's skip, once the clock has run past the first frame: if something is queued past the clock the state becomes playing, as before; if not, the clock stops at the last picture queued and the state becomes buffering, with the stall's start noted. The buffering branch then plays once a second is queued, a drop during it reconnects, and a stall over 10 seconds counts as a drop. The first frame was on screen with time running, so the run counts as played.
- Go to playing whatever is queued and let the playing branch find the stall on the next tick. The state would read playing for a tick before buffering.
- Wait to start the clock until a second is queued. Every start would be a second later, including every zap.

`AVSampleBufferRenderSynchronizer` can still report the time from before `setRate(_:time:)` for a moment. A run that reconnects after playing to 5.08 s and starts at 1.48 s read 5.08 s on its first tick, which looks like a clock past the last picture. A clock past the last picture counts as a stall only 500 ms after the run set its clock; before that the run waits, as it did.

### 2. Pace the test server by the clock

`sendPaced` keeps a due time, adds each step's share of the rate to it, and sleeps until it. A step that ran late shortens the next sleep, so the average rate is the one asked for. A pause moves the due time past the pause. The AntennaDemux tests that use it pass with it. The zap benchmark in the app tests asks for its file's own rate and now gets it.

## Result

With both changes, CI runs 46987156336 and 46991122538 each ran the AntennaDemux suite 4 times and `DemuxResumeTests` 12 times. `bufferedReconnectAtLive` passed all 32 times, in about 6 seconds each, against 8 failures in 16 in run 46979439566 before the fix. The one other failure, in a full run of each, was `FilmReadAheadTests.skipsWithinAndOutside`, whose server does not pace.

## Identifiers

- `DemuxEngine.Current.clockSet`, `DemuxEngine.clockSettles`
- Test `slowReconnectBuffers`: the second connection at 22,000 bytes a second.
