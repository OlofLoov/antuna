# Tasks

## 1. A slow reconnect buffers

- [ ] 1.1 `DemuxEngine.tick()` stops the clock at the last picture and buffers when a starting run's clock is past it, 500 ms after the run set its clock
- [ ] 1.2 `FixtureServer.sendPaced` sleeps until each step is due
- [ ] 1.3 Test: a reconnect onto a provider at 22,000 bytes a second buffers, then plays

## 2. Verify

- [ ] 2.1 Each requirement has a test citing `<capability>/<requirement-slug>`
- [ ] 2.2 `/opsx:verify` passes
- [ ] 2.3 The AntennaDemux suite passes in a CI loop
