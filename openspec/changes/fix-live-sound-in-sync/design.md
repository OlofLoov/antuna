# Design

No screen changes, so no board.

## What was measured

A scratch test played the FFmpeg path against fixtures sent at their own pace and logged, for every buffer the renderers took, its time and the synchronizer's time at that moment.

- `channel.ts` as ffmpeg muxes it, with sound next to the pictures it plays with: no buffer reached a renderer after its time.
- The same file with each sound packet moved about a second of pictures later in the bytes: the clock started at the first keyframe, 1.48 s, and was at 2.08 s when the first sound buffer, timed 1.459 s, reached the audio renderer. All 170 sound buffers in the run arrived after their time. The synchronizer did not hold its clock for the empty audio renderer.

The times in the buffers were checked too. Sound and picture keep the distance they have in the file for every live fixture (AAC, HE-AAC, AC-3, E-AC-3, MP2, 1080i and 576i), so no offset is added to one of them.

Every sound buffer reached the renderer late, and the owner hears sound, which points to the renderer playing late sound late instead of dropping it: a fixed delay of about how far the sound is muxed behind the pictures. A test on the Mac cannot hear the output to confirm that part.

## Decisions

### 1. The run waits for the sound before it starts

Options:

- **The run announces its start once the sound is queued `soundLead` (0.5 s) past the first picture** (chosen). One place, on the demux thread, where the run already waits for the sound's format. A file or a provider that sends a burst has the sound at once, so they start as before. The clock starts when the sound for its first half second is there, and the sound after it keeps arriving half a second ahead as long as the provider keeps its pace.
- Show the first picture with the clock stopped and start the clock once the sound catches up. The first picture shows sooner, but the start moves into `startRun`, `play()` and `tick`, and `tick` runs four times a second, which would delay every film start and skip by up to 250 ms.
- Start the clock at the first picture and drop sound that arrives late. The channel would play silent for good on a provider like the owner's, since every buffer arrives late.

The half second covers the sound a muxer packs into one PES packet (ffmpeg packs about a third of a second) and jitter in the provider's pace.

### 2. How long it waits

The wait ends once the stream read past the first picture reaches `soundWait`, 1.5 s, by decode time. Reading goes on while the run waits, into the picture queue of 120 frames, which deinterlaced 1080i at 60 fields fills in 2 seconds; a longer wait could block the demux thread on a full picture queue before the sound arrives. A channel whose sound is muxed more than a second behind starts with less lead, which is still better than before. A listed sound that sends nothing starts after 1.5 s instead of 0.5 s.

Bytes that end before the run started announce the start once a first picture is queued, so a film skip into its last half second, or a short stream, plays as before instead of failing.

### 3. What it does not wait for

The wait is skipped for a run without a picture (radio, or after `startWithoutPicture`), where the sound is the clock; for a run whose sound cannot be played, or that has none; and while the user scans channels (`waitsForSound` false), where the start is quick and sound is not wanted yet.

## Identifiers

- `DemuxRun.soundLead`, `DemuxRun.soundWait`, `DemuxRun.soundCaughtUp(_:_:_:)`, `DemuxRun.announce(_:_:ready:)`
- Fixture `sound-muxed-late.ts`: `channel.ts` with PID 0x101 moved 70 packets later by `scripts/delay-ts-pid.py`
- `SampleFeed.lastPushed`, the newest buffer handed to a feed, waiting or taken, which the test reads
- Test `DemuxSoundSyncTests`
