# Tasks

## 1. Stalls and reconnects

- [x] 1.1 `tick` stops the clock on buffering and starts it again once `resumeAhead` is queued; `play()` during buffering leaves the rate to `tick`
- [x] 1.2 `dropped` keeps the moment on screen as `resumeAfter`, and `reopen` passes it to the new live run
- [x] 1.3 `ShownSkip` in `DemuxRun` before the live timeline, and `DemuxRun.shift` for the moment on screen
- [x] 1.4 The jump to live at a gap skips the same way; the old recorder stops before the gap; `TimeshiftBuffer.resume()` after a finish
- [x] 1.5 `FixtureServer`: paced live-channel answers with a pause and with a cut
- [x] 1.6 Tests: a provider that pauses, a reconnect at live with and without the buffer, behind live in the buffer, a provider that sends only old pictures, `ShownSkip` on its own, `TimeshiftBuffer.resume()`

## 2. Verify

- [x] 2.1 Each requirement has a test citing `<capability>/<requirement-slug>`
- [x] 2.2 `/opsx:verify` passes
