# Tasks

## 1. Start in step

- [x] 1.1 `DemuxRun` announces the start once the sound is queued `soundLead` past the first picture, or `soundWait` of stream was read, or the bytes ended
- [x] 1.2 `scripts/delay-ts-pid.py` and the fixture `sound-muxed-late.ts`
- [x] 1.3 Test: the clock never runs past the sound queued, with and without the live buffer, for a channel sent at its pace with sound muxed late

## 2. Verify

- [x] 2.1 Each requirement has a test citing `<capability>/<requirement-slug>`
- [x] 2.2 `/opsx:verify` passes
