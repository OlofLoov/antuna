# Proposal

## Why

> As a viewer watching an episode, I want +10 seconds to move me 10 seconds on, so a skip never shows me again what I just watched.

On the owner's Apple TV, skipping forward in a movie or episode replayed the last few seconds instead of moving on. The player controls work out the right target and ask the engine for it. The FFmpeg path then opened the film at the keyframe at or before the target and started the picture and the clock there. IPTV episodes often have keyframes 10 seconds or more apart, so +10 seconds from a point just after a keyframe landed back on that same keyframe. The picture jumped back and the position went backwards. In a test with keyframes 10 seconds apart, a skip to 13 seconds starts at 10 and a skip to 23 starts at 20.

## What Changes

- A film opened at a saved time or a skip reads from the keyframe before the time, as now, but the pictures before the time are decoded and not shown, and the sound before it is dropped. The clock starts at the time asked for, so the first picture is the one at that time and the position reads that time.
- The same applies to a film that resumes after a reconnect, which reopens at the time it dropped.

Out of scope: Apple's player, which skips with a half-second tolerance and lands near the target already; live TV and the live buffer, which do not skip by time on this path; skips past the end, which finish the film as before.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `playback-engine`: "Films start where you left off, skip, and end" says a skip lands within a second of its target however far apart the keyframes are, and gains "Keyframes far apart".

## Impact

- Platforms: iPhone, iPad, Mac and Apple TV, which share the FFmpeg path.
- Code: `DemuxRun` and its pump state in AntennaDemux. A new fixture, `sparse-keyframes.mkv`, made by `scripts/make-stream-fixtures.sh`.
- Depends on nothing open.
