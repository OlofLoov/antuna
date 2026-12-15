# Proposal

## Why

> As a viewer binging a series on Apple TV, I want the Next episode button to have focus when it shows, so one press of select plays the next episode.

The owner, on 2026-12-15: "When play next episode comes, it must be just clicking OK on the remote." Today the button shows in the last minute but the viewer has to swipe down to focus it first. Only the Up next card, in the last 15 seconds, takes focus on its own.

## What Changes

- Apple TV: when the Next episode button shows and the picture has focus, the button takes focus. Select plays the next episode.
- The remote keeps working as it does on the picture: clicks left and right skip 10 seconds, play/pause pauses, a slide shows the bar, holding left or right scans.
- Back on the button puts focus on the picture and the button stays. It does not take focus again while it shows. Swiping up or down away from it counts the same way.
- The button does not take focus from the bar's Audio and Subtitles button or the panel, and not while a slide's target shows. Select with a target plays from the target, also when the button has focus.
- The card still takes focus on Play now when it replaces the button.
- iPhone, iPad and Mac: no change. The button is a tap or a click there, with no focus to move.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `up-next`: "Up next on the Siri Remote" gives the button focus when it shows.

## Impact

- Platforms: Apple TV only.
- Code: `TitleRemoteLayer` in `ShelfPlayerView.swift`, `TitleRemoteMoves`.
- Tests: `TitleRemoteMovesTests`, `ShelfTVUITests`.
- Board: `TV-Title-Player-NextButton` says the button takes focus when it shows.
- Depends on nothing open.
