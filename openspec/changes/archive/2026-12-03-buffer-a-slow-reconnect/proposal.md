# Proposal

## Why

> As a viewer whose provider is slow after a drop, I want the channel to come back and say it is buffering, so I am not left looking at "Reconnecting" while the picture moves under it.

A live channel with the live buffer on that dropped and reconnected to a provider sending slower than the channel plays could stay on "Reconnecting" for good. The run after the reconnect starts at the newest keyframe, with nothing queued past it, so the clock ran past the last picture at once. The engine only moves a starting run to playing while the clock is behind the last picture, and only handles a stall once it is playing, so it never did either. When that connection ended too, the engine did not count it as a drop, because it was not playing or buffering, and nothing tried again.

The test `with the live buffer, a drop at live resumes after the last frame shown` failed on about half of CI's macOS runs this way. The engine log there shows the run ready at 5.48 s and the state still reconnecting 2.6 s later when the provider closed.

## What Changes

- A run whose clock has passed its last picture before it reached playing, after a load, a reconnect or a film's skip, counts as a stall: the clock stops at the last picture, the state is buffering, and it plays once a second is queued, as a stall while playing does. A drop in that state reconnects.
- The test server paces its live channels by the time each step is due, so it sends at the rate a test asks for on a slow machine too.

Out of scope: how long a reconnect waits for the moment shown before playing what comes (four seconds, unchanged), and Apple's player.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `playback-engine`: "A dropped channel reconnects" gains "A provider slower than the picture after a reconnect".

## Impact

- Platforms: iPhone, iPad, Mac and Apple TV, which share the FFmpeg path.
- Code: `DemuxEngine.tick()` in AntennaDemux, and `FixtureServer.sendPaced` in AntennaTestSupport.
- Depends on nothing open.
