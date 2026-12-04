# Design

## Boards

- `TV-Title-Player-Scan` (new): the Apple TV bar while fast-forwarding at 2×, with the speed badge in place of the play glyph, and the remote's actions.
- `iPhone-Title-Player-Scan` (new): the iPhone controls while rewinding at 3×, with the badge above the middle row.
- `TV-Title-Player-Transport`, `iPhone-Title-Player-Transport`, `iPad-Title-Player-Transport`: their notes name the hold and the long press and point at the scan boards.
- `Mac-Menus-Playback`: Rewind and Fast Forward after the skip items, dimmed on Live.

iPad and Mac use the iPhone controls at their own size (`Transport.Controls`), so the badge sits above the middle row there too and has no board of its own.

Design-system requirements followed: `design-system/playback-glyphs-keep-their-meaning` (the fast-forward and rewind glyphs do not flip in Arabic, and Shift-Left fast-forwards there as Left skips forward), `design-system/progress-runs-in-the-reading-direction`, `design-system/text-meets-contrast-minimums` (ground text on the white capsule, as the scrub target), `design-system/liquid-glass-stays-on-the-navigation-layer` (the badge is a plain capsule, not glass), `design-system/type-uses-text-styles` (headline), `design-system/accessibility-identifiers-follow-the-board` (`title.transport.scan`).

Not drawn: the Apple TV hint legend while scanning, which follows `TV-Hints-Movies` with three lines in the caption style.

## Decisions

### 1. Stepped seeks, not a playback rate

Options:

- **Stepped seeks** (chosen). The engine pauses when the scan starts. The scan's time runs at N times the wall clock, and the player asks the engine to move there at a steady pace, keeping the picture wherever each move lands. Both engines already move a paused film and show the picture where it lands, because skips while paused do that today. One code path serves both engines and both directions, there is no sound to silence, and the engine protocol does not change.
- `AVPlayer.rate` of 2, 3, 4 and -2 to -4. Plays sound at speed unless muted, needs an I-frame playlist or a decoder able to run backwards for rewind, and has no counterpart on the FFmpeg path, which would need a second scheme for raw MPEG-TS and Matroska files.
- A synchronizer rate above 1 on the FFmpeg path. Forward only, decodes every frame at 4 times the bit rate from the network, and the sound renderer would have to be cut.

### 2. Pace: one move in flight, at most one every half second

The scan keeps the time it last asked for, whether a move is on its way, and when the last one started. Every 250 ms the transport recomputes the scan time for the bar. It asks for a new move only when none is on its way, at least 500 ms have passed since the last one started and the time has changed. It always asks for the newest time, so a slow move is never followed by a backlog of stale ones. A slow server lowers the picture rate; the time on the bar keeps the speed.

On Apple's player a move uses the existing half-second tolerance, so it needs no decoding past the nearest keyframe and the picture can update twice a second. On the FFmpeg path a move reopens the film at the keyframe before the time and decodes up to it (`skip-lands-on-the-asked-time`). That change measured four skips in a row with keyframes 10 seconds apart at under 4 seconds on a Mac, about one second each. At 4× the picture then moves about 4 seconds of film per update, which is enough to recognise a scene. Not measured on an Apple TV for this change.

### 3. No keyframe-only landing for now

A scan move could stop at the keyframe before the time and skip the decoding up to it. That would need a second seek call on `PlaybackEngine`, a flag through `RoutedEngine`, `AVPlayerEngine` and `DemuxEngine`, and a rule for which landing the final move uses. On the files with keyframes 1 to 2 seconds apart that most providers send, the saving is a second of decoding at most. The accurate seek is kept for every move; if the owner finds scanning slow on long-GOP files, a keyframe landing for scan moves is the next step, measured then on the device.

### 4. Speeds and steps

The speeds are a ladder: 4× back, 3× back, 2× back, 2× forward, 3× forward, 4× forward. A click or tap toward the future moves one rung right, toward the past one rung left, and the ends hold. There is no 1× rung, so leaving forward goes straight to 2× back. When the speed changes, the scan takes its current time as the new base, so the time on the bar never jumps.

### 5. Start, end and the ends of the title

- Start: the time on screen (`TitleTimeline.time`), and whether the title was playing.
- Play, select or Space: one move to the scan time, then play.
- Menu or Escape: one move back to where the scan began, then play if it was playing.
- The scan reaches the end: one move to the end and no play, so the film finishes as a skip past the end does and up next takes over for an episode. Asking the engine to play after it ended would start the film again.
- The scan reaches the start: one move to the start, then play.
- A title with no length from the stream scans forward without an end; only the start stops it.
- A title that has ended does not scan. Moving an ended title reopens it and plays (`ShelfPlayback.seek`), which would play sound mid-scan. Skips and drags still work there.
- A refused move ("This stream can't skip") ends the scan and plays on if it was playing.
- A drag of the scrubber during a scan ends the scan without moving; the release then moves once and plays.

### 6. Input on each platform

- Apple TV: `TitleRemote` adds a long-press recognizer for each of the left and right arrow presses (0.5 s), and each tap recognizer requires its long press to fail, so a held press never also skips. Clicks while scanning step the speed through `TitleTransport.skip`. A slide on the touch surface does nothing while scanning, since the title is paused under the scan and a slide while paused would set a target.
- iPhone, iPad and Mac: back 10 and forward 10 become `HoldButton`s, whose click after a hold does nothing. The hold starts the scan; a tap while scanning steps it. Double taps on the picture and the scrubber's VoiceOver swipes call the same skip, so they step a running scan too. VoiceOver gets Rewind and Fast Forward as named actions on the skip buttons.
- Keyboard: `KeyCommand.rewind` (Shift-Left) and `.fastForward` (Shift-Right), on the movie player only, with the arrows swapped in a right-to-left language as for the skips. They are in the Playback menu on iPad and Mac and are hidden key commands on iPhone and in a narrow iPad window, like the skips. Escape cancels the scan before it closes the player. Holding the arrow keys without Shift keeps skipping 10 seconds per key repeat: SwiftUI's keyboard shortcuts do not report a held key, and Shift-arrow gives the same scan without one.

### 7. Up next and still watching

Every scan action calls `Dependencies.input`, so the still-watching run starts again. While a scan runs the player shows neither the Next episode button nor the Up next card on any platform. The positions the scan's moves report still reach `UpNextTimer`, so when the scan ends near the end of an episode the card shows at once. The countdown only runs while the engine plays, so it does not count during a scan.

### 8. Remote hints

`ControlHintScreen.titlePlayer` without the Next episode button swaps "Play/Pause, Pause or play" for "Hold left or right, Fast-forward or rewind", keeping five lines. A new `ControlHintScreen.titleScan` lists click left or right "Change speed", Click "Play from here" and Back "Cancel". It counts as the same place as the title player, as scrubbing does, so starting a scan does not bring a faded legend back.

## Identifiers

- AntennaCore: `TitleScan` (`Player/TitleScan.swift`) with `speed`, `isForward`, `rate`, `origin`, `time(at:)`, `step(forward:at:)`, `end(at:)`, `nextMove(at:)`, `moveLanded()`, `badge(_:)`, `spoken(_:)`, `TitleScan.ladder`, `TitleScan.moveEvery`. `RemoteControl.holdLeftRight`. `ControlHintScreen.titleScan`. `KeyCommand.rewind`, `KeyCommand.fastForward`.
- App: `TitleTransport.beginScan(forward:)`, `playFromScan()`, `cancelScan()`, `scan`, `isScanning`, `Dependencies.now`, `Dependencies.scanTick`. `Transport.Scan` (badge values), `Transport.ScanBadge`. `PlaybackCommands.rewind`, `.fastForward`. `TitleRemote.held`.
- Accessibility: `title.transport.scan` on the badge.
- UI tests: `ShelfPlayerUITests` (iPhone long press) and `ShelfTVUITests` (Apple TV held press).
