# Tasks

## 1. Engines

- [ ] 1.1 `PlaybackEngine.seekToKeyframe(near:)` with its default; `RoutedEngine` passes it on
- [ ] 1.2 FFmpeg: a keyframe move opens the run at the keyframe with no hidden pictures and returns once the picture shows; a frame test on `sparse-keyframes.mkv`, paused, with scan-paced moves, sees the picture change on each move
- [ ] 1.3 FFmpeg: moves use `RetryPolicy.seek`; a test that scan-paced moves within the read-ahead make no request to the server
- [ ] 1.4 FFmpeg: a move clears the reopen a pause during a reconnect set; a test that pauses during a reconnect, moves and plays from the move
- [ ] 1.5 Apple's player: keyframe move, `seek` checks it finished, a move after a pause during loading moves the next open, a reconnect keeps a paused title paused; a test for the pause during loading

## 2. Transport

- [ ] 2.1 `TitleScan.shown` and landing-paced moves; core tests
- [ ] 2.2 `TitleTransport` keeps one move in flight and adds presses to the pending target, holds them while loading or reconnecting; tests for five quick skips and for skips while loading
- [ ] 2.3 Scans use the keyframe move, show its time, end on a failed move or failed state, and start only while playing, paused or buffering; tests for a slow move, a failed move and a scan refused while loading
- [ ] 2.4 Apple TV: a hold drops a target set by the touch still on the surface; a transport test for slide then scan
- [ ] 2.5 `HeldPress(remembersUntilRelease:)` in `HoldButton`; a test for a 3 second hold

## 3. Verify

- [ ] 3.1 Each requirement has a test citing `<capability>/<requirement-slug>`
- [ ] 3.2 `/opsx:verify` passes
