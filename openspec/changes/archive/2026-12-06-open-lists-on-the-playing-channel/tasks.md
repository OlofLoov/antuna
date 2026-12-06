# Tasks

## 1. Apple TV overlay

- [x] 1.1 `ChannelOverlayModel.open` picks the last group only when it holds the playing channel, else the channel's own group, else All channels
- [x] 1.2 Unit tests: the playing channel outside the last group, far down a large group, nothing playing
- [x] 1.3 UI tests: reopening on a channel 31 rows down its group, and on a channel from Recents outside the last group

## 2. iPhone, iPad and Mac list

- [x] 2.1 `LiveModel.playingRow`, and `LiveChannelList` scrolls the playing row to the middle when the list appears or the group changes
- [x] 2.2 Unit tests for `playingRow`; a UI test that plays Harbour 450 from Search, then switches groups

## 3. Verify

- [x] 3.1 Each requirement has a test citing `<capability>/<requirement-slug>`
- [x] 3.2 `/opsx:verify` passes
