# Tasks

## 1. Model

- [x] 1.1 `PlaybackFailure.isAboutTheChannel` in AntennaCore with a test over every case
- [x] 1.2 `PlayerModel` launch flag: set by `tunedAtLaunch()`, cleared by a tune, Try again, `.playing` and `endLaunchQuiet()`
- [x] 1.3 Live marks its launch tunes (`replay`, the reconcile re-tune) and ends the quiet on a pick
- [x] 1.4 The Apple TV shell marks `considerTune` and the reconcile re-tune; `showLaunchFailure()` opens the overlay or ends the quiet

## 2. Screens

- [x] 2.1 Boards `iPhone-Launch-NotResponding`, `iPad-Launch-NotResponding`, `TV-Overlay-NotResponding`
- [x] 2.2 `Browse.NotRespondingPicture` and the not-responding banner on iPhone, iPad and Mac, with previews
- [x] 2.3 Sideways iPhone stays out of full screen while the launch channel is quiet
- [x] 2.4 Apple TV: the dark ground, the overlay opening itself with `ChannelOverlay.Notice`, Menu to the error with Try again focused
- [x] 2.5 The three new strings (the banner, the overlay line, the picture's VoiceOver hint) in every language in `Config/languages`

## 3. Verify

- [x] 3.1 Unit tests on iPhone and Apple TV: quiet at launch, not after play or a pick, the reconcile re-tune, offline and login, Try again's spinner, sideways, the overlay and Select
- [x] 3.2 UI tests: the launch banner on iPhone; `PlayerErrorTVUITests` presses Menu to reach the error, and the overlay opening itself
- [x] 3.3 Each requirement has a test citing `<capability>/<requirement-slug>`
- [x] 3.4 `/opsx:verify` passes
