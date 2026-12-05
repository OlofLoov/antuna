# Proposal

## Why

> As a viewer watching live TV on Apple TV, I want the sound to match the picture from the moment a channel starts.

The owner, on 2026-12-05, on an Apple TV 4K with tvOS 27.2.1: on live channels the sound is clearly behind the picture, from the start of the channel, with no stall before it. Films play in step on the same Apple TV and speakers, so the speakers are not the cause.

Xtream live channels are raw MPEG-TS and play on the FFmpeg path. A run starts its clock at the first keyframe as soon as that picture is queued and the sound's format is known, or half a second of the stream has been read. Broadcast muxers send sound later in the bytes than the pictures it plays with, often by most of a second. A provider that sends from the live edge sends at the pace the channel plays, so the sound for the first picture arrives after the clock has passed it, and every sound buffer after it does too.

A test that sends a channel at its own pace, with each sound packet moved 0.8 seconds of pictures later in the bytes, shows it: the clock ran with no sound queued at all, with and without the live buffer. On a file, or a provider that sends a burst at the start, the sound is read long before its time, which is why films and some channels play in step.

## What Changes

- A run waits to start until its sound is queued half a second past the first picture, so the sound after it reaches the audio renderer ahead of its time.
- The wait ends after a second and a half of stream past the first picture, read by its times, for a channel whose sound is muxed further behind or never comes. That keeps the run from filling the picture queue while it waits.
- Bytes that end before the wait is over still start the run, as a short film near its end does.
- A run with no picture, a run with no playable sound and a run started while the user scans channels start as before.

Out of scope: Apple's player for HLS, which buffers on its own; sound that falls behind after the start, as after a provider that slows down mid-stream (`a-dropped-channel-reconnects` covers stalls); output latency of the speakers, which the owner ruled out.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `playback-engine`: new "Sound and picture start in step".

## Impact

- Platforms: iPhone, iPad, Mac and Apple TV, which share the FFmpeg path.
- Code: `DemuxRun` (`announce`) and the new `DemuxRun+Start` (`soundCaughtUp`, `soundLead`, `soundWait`), `SampleFeed.lastPushed` for the test. A new fixture `sound-muxed-late.ts`, made from `channel.ts` by `scripts/delay-ts-pid.py`.
- Channel switching: on a provider that sends from the live edge with sound muxed late, the first picture shows later by the time the sound takes to arrive, up to a second and a half. On a provider that sends a burst, nothing changes.
- Depends on nothing open.
