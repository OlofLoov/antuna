# Tasks

## 1. Engines

- [x] 1.1 A failing test that drops a film mid-play and expects it to resume where it dropped; the FFmpeg path reopens at that time
- [x] 1.2 `ReconnectBudget` gives up a minute after a drop with no play; unit tests for the dead connection and for play between drops
- [x] 1.3 The FFmpeg tick counts play only when the clock runs with pictures ahead, including when buffering ends
- [x] 1.4 The stall watch on Apple's player covers a reconnect that opened and has not played; a test that a reconnect whose segments never come moves to the next attempt

## 2. Screen

- [x] 2.1 `PlayerModel` shows the spinner at once on a drop and the reconnect line after three seconds, kept through buffering and later attempts
- [x] 2.2 `PlayerStatus.Reconnecting` goes; the waiting layer draws every waiting state with the ring; previews for Apple TV and iPhone
- [x] 2.3 The new string in every language in `Config/languages`; the old one removed
- [x] 2.4 Board `TV-Player-Reconnecting`; `TV-Player-Buffering` note updated
- [x] 2.5 UI tests on iPhone and Apple TV for the spinner and the line

## 3. Verify

- [x] 3.1 Each requirement has a test citing `<capability>/<requirement-slug>`
- [x] 3.2 `/opsx:verify` passes
