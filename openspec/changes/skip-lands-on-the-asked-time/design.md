# Design

No screen changes, so no board. The movie controls already compute the target and show it while the skip is on its way.

## Root cause

`DemuxEngine.seek(to:)` reopens the film with the target as its start position. `DemuxRun` asks FFmpeg to seek with `AVSEEK_FLAG_BACKWARD`, which lands on the keyframe at or before the target, and the run then queued every picture from that keyframe and started the clock at it. With keyframes 1 second apart, as in the older fixtures, that error stays under a second. With keyframes 10 seconds apart a skip from 12 to 22 seconds started at 20, and a skip from 3 to 13 started at 10, which the viewer had just watched. The engine log showed it as `demux seek … to 13s` followed by `ready at 10.0s`.

Ruled out: the controls (`TitleTimeline.skipped` gives the right target), the live reconnect skip `ShownSkip` (built only for runs with no length, and a film seek clears `resumeAfter`), and Apple's player, which seeks with a tolerance of half a second either side of the target and so never lands a keyframe interval early.

On the FFmpeg path a skip now lands within a frame of its target. The requirement keeps "within a second" because Apple's player keeps its half-second tolerance.

## Decisions

### 1. Decode up to the target, show from it

Options:

- **Decode from the keyframe, show from the target** (chosen). The run keeps the target in the stream's own times (the seek origin plus the start position). A compressed picture that ends by the target is queued with `kCMSampleAttachmentKey_DoNotDisplay`, so the video renderer decodes it for the pictures that refer to it and never shows it. A picture that arrives decoded (MPEG-2 from the software decoder, or a deinterlaced one) is dropped, since its decoder state lives outside the renderer. Sound that ends by the target is dropped, before and after the first picture, since a container's sound can trail its pictures. The clock starts at the target.
- Seek to the keyframe after the target. Lands up to a keyframe interval late, 10 seconds and more on these files, and a skip back could land after where it started.
- Seek with `AVSEEK_FLAG_ANY` to the packet at the target. The pictures before it were never read, so the first ones decode to broken blocks until the next keyframe.

A picture counts as before the target when its time plus its duration is at or before it, so the picture on screen at the target is shown.

### 2. Where the clock starts

The run starts at the target when the first picture shown is at most half a second after it, and at that picture otherwise. In decode order a picture after the target can come before the B-frame that covers it, and starting the clock at the later picture would drop the B-frame as late. A seek that FFmpeg lands well after the target, as an MPEG-TS seek by bytes can, starts at the picture it found, as before.

The hiding stops at the first keyframe after the start, so a file whose times go backwards later never hides pictures for the rest of the film.

### 3. Cost

A skip reads the same bytes as before, from the keyframe on. The renderer decodes up to a keyframe interval of pictures before it shows one, about 250 pictures for 10 seconds at 25 frames a second. In the test with keyframes 10 seconds apart, four skips in a row, each playing before the next, took under 4 seconds on a Mac. The first-frame timeout of 15 seconds still covers the skip.

## Identifiers

- `PumpState.target`
- `DemuxRun.reorderReach`, `DemuxRun.startTime(first:target:)`, `DemuxRun.ends(_:by:)`, `DemuxRun.hide(_:)`
- Fixture `sparse-keyframes.mkv`: 24 seconds of 320x180 H.264 at 25 frames a second with keyframes at 0, 10 and 20 seconds, and AAC sound.
