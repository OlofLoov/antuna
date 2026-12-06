# Design

No new screen. The overlay follows `Main`, the Live list `iPhone-Live-Groups` and `iPad-Live-Groups-Search`. Neither board changes, only where the list starts.

## What was checked

The first guess was that on Apple TV focus is asked for a row the lazy list has not built yet, and tvOS drops it. Two UI tests on the tvOS simulator, with 20 000 channels in 300 groups, did not show that. Reopening the overlay focused the playing row 31 rows down a group, and a row at the bottom of All channels, 20 000 rows down. Both passed before any change.

The test that failed before the change plays a channel from Recents after tuning from another group. The overlay opened the last group at its first row, which is what the owner describes. A real Apple TV is slower than the simulator, so a dropped focus there is not ruled out, but neither the code nor the simulator points to it.

## Decisions

### 1. Which group the Apple TV overlay opens

Options:

- **The last tuned group if it holds the playing channel, else the playing channel's own group, else All channels** (chosen). The playing channel is highlighted whenever a channel plays, and the group the user tuned from still wins when it holds the channel.
- All channels whenever the last group does not hold the channel. It always holds it, but drops the user into the longest list, sorted by number, far from the channels they browse.
- Keep the last group and its first row, as before. That is the owner's complaint.

`open` leaves the last tuned group as it is, so swipes on the picture and the info bar's position work as before (`tv-zap-bar-and-number-entry`).

### 2. Where the iPhone, iPad and Mac list opens

The list scrolls the playing row to its middle when it appears and when the open group changes, if the group's rows hold it. It does not follow later picks or filter changes, so a tap on a row never moves the list under the finger. The scroll runs in a task, since the list built for a new group gets its rows on the next pass.

## Identifiers

- `ChannelOverlayModel.open(_:playing:)`
- `LiveModel.playingRow`, nil unless the open group's rows hold the listed channel
- `LiveChannelList.scrollToPlaying(_:)`
- Tests: `ChannelOverlayModelTests`, `LivePlayingRowTests`, `ShellUITests.testTheOverlayOpensOnThePlayingChannelOutsideTheLastGroup`, `ShellUITests.testTheOverlayReopensOnThePlayingChannelFarDownItsGroup`, `LivePlayingRowUITests`
