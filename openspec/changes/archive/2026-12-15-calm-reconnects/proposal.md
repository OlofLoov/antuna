# Proposal

## Why

> As a viewer whose episode or channel loses its connection, I want the picture to wait quietly and pick up where it was, and to be told plainly when it cannot.

The owner, on 2026-12-15, on Apple TV while playing an Xtream series episode: "sometimes the sound disappears and that part 'Reconnecting… attempt…' is not really optimal UX or UI design, something better must be possible. Also when that actually happens it seems it does not always recover; a different spinner shows. Is that a buffer overflow or what?"

It is not a buffer overflow. Tests against the fixture server on the FFmpeg path, which plays Matroska episodes and any file Apple's player hands over, found the first two faults below; the third comes from reading Apple's player engine and could not be reproduced on the simulator, which does not play progressive MP4 from a local server:

1. A film or episode that dropped reconnected at the time it was opened at, not where it was. An episode started from the beginning went back to its start; one resumed from a saved time went back to that time. The test drops `channel.mkv` at 3.2 s after opening it at 1 s and saw it resume at 1.0 s.
2. With the provider gone, each attempt waits out the 8 second connect timeout. The 8 attempts took 2 minutes 15 seconds, after a 10 second stall, before the error with Try again showed. The screen alternated between the spinner and "Reconnecting… attempt n of 8" for all that time, which reads as stuck.
3. On Apple's player, used for MP4 episodes and HLS, a reconnect that opened but never played stayed on its attempt for good, since only a stall after playing was timed.

The sound going first is how a stall starts. When the provider stops sending, the sound queued runs out a fraction of a second before the pictures queued, because the file interleaves sound slightly behind the picture (0.16 s in the test file). The picture plays on for that moment and then holds with the spinner. Both queues have fixed limits, and the clock keeps running when the sound runs dry, so nothing overflows.

## What Changes

- A film or episode reconnects at the time on screen when it dropped.
- A minute after a drop with no play in between, the next failed attempt ends in the error with Try again, so a dead connection fails in about a minute instead of over two.
- On Apple's player, a reconnect that does not play within 10 seconds counts as another drop.
- The player no longer counts attempts on screen. A drop shows the spinner over the held picture at once, the same one as buffering, and after three seconds the line "Connection lost. Reconnecting…" under it. Buffering and loading between attempts keep that look. When the engine gives up, the error with Try again shows as before. Live channels, films and episodes look the same.

Out of scope: stopping the picture when the sound runs out, which would turn every gap in a channel's sound into a stall; the 10 second stall before a drop counts; the error screen itself.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `playback-engine`: "A dropped channel reconnects" resumes a film where it dropped, gives up a minute after a drop with no play, and retries a reconnect that never plays.
- `player-controls-and-playback-errors`: "A dropped stream shows that it is reconnecting" shows the spinner and a delayed line instead of the attempt count.

## Impact

- Platforms: iPhone, iPad, Mac and Apple TV, which share both engines and the player model.
- Code: `ReconnectBudget` and `RetryPolicy.reconnectWindow` in AntennaCore; `DemuxEngine` reconnects (`filmResume`, `shownFilmTime`) and its tick; `AVPlayerEngine.reopen` and its stall watch; `PlayerModel` waiting states; `PlayerStatus` loses its `Reconnecting` view; one new string in each language.
- Boards: new `TV-Player-Reconnecting`; `TV-Player-Buffering` drops the attempt-count note.
- Depends on nothing open.
