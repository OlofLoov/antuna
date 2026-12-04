# Tasks

## 1. Boards

- [x] 1.1 `TV-Title-Player-Scan` and `iPhone-Title-Player-Scan`
- [x] 1.2 Notes on `TV-Title-Player-Transport`, `iPhone-Title-Player-Transport` and `iPad-Title-Player-Transport`; Rewind and Fast Forward on `Mac-Menus-Playback`

## 2. Core

- [x] 2.1 `TitleScan`: the speed ladder, the time at a given moment, steps that keep the time, the end and the start, the pace of moves, the badge and the spoken text
- [x] 2.2 `KeyCommand.rewind` and `.fastForward` with their keys, swapped right to left, on the movie player only
- [x] 2.3 `RemoteControl.holdLeftRight`, the title player's hold line and `ControlHintScreen.titleScan`
- [x] 2.4 Tests with a fake clock, citing the requirements

## 3. App

- [x] 3.1 `TitleTransport`: begin, step, play from, cancel, the end and the start, refused moves, drags during a scan, controls kept up, input noted
- [x] 3.2 Apple TV: held left and right in `TitleRemote`, select, play/pause and Menu during a scan, the badge on the bar, hints, no up next while scanning
- [x] 3.3 iPhone, iPad and Mac: hold on the skip buttons, the badge above the middle row, VoiceOver actions, Shift-arrow keys and menu items, Escape, no up next while scanning
- [x] 3.4 Strings in every language in `Config/languages`
- [x] 3.5 Unit tests in `TitleTransportScanTests`; UI tests in `ShelfPlayerUITests` and `ShelfTVUITests`, run on local simulators

## 4. Verify

- [x] 4.1 Each requirement has a test citing `<capability>/<requirement-slug>`
- [x] 4.2 `/opsx:verify` passes
