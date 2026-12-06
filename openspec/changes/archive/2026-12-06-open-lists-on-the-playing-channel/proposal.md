# Proposal

## Why

> As a viewer hopping channels, I want the channel list to open on the channel I am watching, so I can move to the ones next to it without scrolling.

The owner, on 2026-12-06, mostly on Apple TV: "when opening a channel list that one is already playing (which should be the default one) I expect the playing channel to be selected in that list." Today they scroll down the whole list to get back to it.

On Apple TV the overlay opens on the group the user last tuned from. A channel played some other way (swipe left for the previous channel, Recents, Search, a Top Shelf card) is often not in that group, so the overlay opens that group at its first row.

On iPhone, iPad and Mac the Live list always opens at its top. A channel played from Search, or one far down a group the user comes back to, sits off screen.

## What Changes

- Apple TV: the overlay opens on the last tuned group when it holds the playing channel, else on the playing channel's own group, else on All channels, with the playing channel highlighted. The last tuned group itself does not change, so swipes on the picture and the info bar work as before. With nothing playing the overlay opens as before.
- iPhone, iPad and Mac: when Live's list shows a group that holds the playing channel, it opens with that channel in the middle, also after picking another group. A group without it, or a filter that hides it, opens at the top as before.

Out of scope: the Guide's current group on Apple TV and the info bar's list, which follow the last tuned group; tapping the Live tab again, which still goes to the top; the Groups sheet, which already opens on the open group.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `tv-channel-overlay`: "It opens where the user left off" opens the playing channel's own group when the last group does not hold it.
- `live-tv-on-iphone-ipad-mac`: "Pick a group" opens the list on the playing channel when the group holds it.

## Impact

- Platforms: Apple TV (overlay), iPhone, iPad and Mac (Live list).
- Code: `ChannelOverlayModel.open`, `LiveModel.playingRow`, `LiveChannelList`. The Live UI fixture gains Home's 600 Harbour channels under `-ui-testing-many-channels`.
- Depends on nothing open.
