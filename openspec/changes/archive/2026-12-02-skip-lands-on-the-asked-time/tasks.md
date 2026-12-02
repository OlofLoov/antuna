# Tasks

## 1. Skips land on the asked time

- [x] 1.1 `DemuxRun` keeps a film's target, queues the pictures before it marked not to be shown, drops decoded ones and the sound before it, and starts the clock at it
- [x] 1.2 `sparse-keyframes.mkv` in `scripts/make-stream-fixtures.sh` and the fixture list
- [x] 1.3 Tests: repeated skips forward and back between keyframes 10 seconds apart, the pictures and sound of a film opened between them, and the open-GOP start now showing the asked time

## 2. Verify

- [x] 2.1 Each requirement has a test citing `<capability>/<requirement-slug>`
- [x] 2.2 `/opsx:verify` passes
