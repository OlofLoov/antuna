# Device checklist

Checks that no simulator, CI runner or `swift test` can make: a real iCloud
account syncing between two devices, Siri, Picture in Picture, a receiver, a
real purchase, timings on named hardware. Each item names the OpenSpec change
and task, or the pull request, it came from, what to do and what you should
see. Run them in one
sitting per section, with the devices on the same Wi-Fi.

## The rule

A change is archived when everything in it is built, every requirement has a
test that a simulator, CI or `swift test` runs and that cites it, and what is
left can only be checked on hardware, with a real iCloud account or with a real
purchase. Its task is ticked with a pointer to this file, and the check lives
here. A change stays open while code or a test a simulator can run is missing.

Until 2026-11-13 such changes stayed open instead, as `complete-source-management`
did with its one two-device check. That left 25 changes unarchived and the main
specs out of date, so the checks moved here.

When an item fails, open a `fix-...` change that cites the requirement named in
the item. The archived change stays archived. When an item passes, tick it here
and add the date and devices next to it.

## Setup

- iPhone and Apple TV 4K on tvOS and iOS 26 or later, signed in to the same
  Apple Account, with iCloud Drive and iCloud Keychain on.
- An iPad and a Mac on macOS 26 for the items that name them, on the same
  account. One iPad item needs it signed out of iCloud.
- A development build of Antuna on each device (Xcode Run with
  `Config/Local.xcconfig` set), or TestFlight for the purchase items.
- An M3U playlist and an Xtream login you own. For the timing items, a source
  with about 20 000 channels and a seven-day guide.

## Merged 19 to 21 November

Checks from the pull requests merged on those days, one sitting per device.
Each names the pull request. Use a profile "Dad" next to Main, a group
passcode, an Xtream source with movies and series, the large source, and the
4K HEVC film with Dolby TrueHD 7.1 that showed green flicker. The Xcode items
need the device attached to Xcode with the console open.

### iPhone

- [ ] **#488, the tab bar.** Open Antuna with the Xtream source. Expect
  Live, Guide, Movies and Series as tabs, Search as a round button at the
  trailing end, and no Settings tab or Movies | Series switch.
- [ ] **#488, the profile button.** Tap the profile circle at the top right of
  Live, then of Movies. With one profile Settings opens as a sheet with Close;
  with Dad added, a menu offers Switch profile and Settings.
- [ ] **#488, genres.** On Movies tap the genre button, type two letters in
  the Genres sheet with the keyboard up, pick one. Expect the sheet to stay
  half height above the keyboard and the rows to turn into a grid.
- [ ] **#486, My list.** On the Movies banner expect Play and Info on one row,
  Trailer and Add to My list under them. Tap Add to My list: it reads Remove
  from My list. Switch the iPhone to German and check no label is cut.
- [ ] **#485 and #493, accent.** In Settings, Appearance pick Amber for Dad.
  Expect the tint, progress bars and a picked genre chip in Amber, with dark
  labels on Play, Connect and the picked chip. Switch to Main: Blue.
- [ ] **#487, app icon.** In Settings, Appearance, App icon pick Teal and
  accept the system alert. Expect the teal icon on the Home Screen. Set Home
  Screen icons to Dark, then Tinted, and pick Light: in Dark it looks like
  Mono, which design.md expects.
- [ ] **#492, plural forms.** Switch the iPhone to Arabic and open Live's
  group sheet. Expect counts in Arabic forms (one, two, a few, many), and
  VoiceOver on a group row reads its count in Arabic, not English.
- [ ] **#476, Picture in Picture.** From Xcode, play a channel and swipe home.
  Expect no "_UIReplicantView ... UIHostingController.view" line in the
  console when the window opens or closes.
- [ ] **#474, picture after the background.** Play a raw `.ts` channel, lock
  the iPhone for a minute with the sound on, then unlock. Expect the picture
  moving again within two seconds, not frozen with the sound going.
- [ ] **#472, skipping in the film.** Play the 4K HEVC film and skip forward
  and back ten times. Expect no green flash after any skip.
- [ ] **#495, typing with the large source.** Type a channel name letter by
  letter in Live's filter, then in Search. Expect each letter to narrow the
  list with no stall, and posters in Movies rows sharp, not soft.

### iPad

- [ ] **#488, narrow window.** In Split View, make Antuna the narrow side.
  Expect the iPhone tab bar with Movies, Series and the search button; widen
  it and the sidebar is back, Series with the stacked-rectangles symbol.
- [ ] **#486, banner in German.** Set the iPad to German, open Movies in
  portrait on an 11-inch iPad. Expect the banner's buttons on one line, past
  the copy's width if needed, none cut.
- [ ] **#487, app icon.** Pick Violet in Settings, Appearance, App icon.
  Expect it on the iPad's Home Screen while the iPhone keeps Teal.
- [ ] **#492, arrow keys right to left.** Switch the iPad to Arabic, attach a
  keyboard, type in Search and press the right arrow on the results. Expect
  the highlight to move to the item drawn to its right. Do the same on a
  series' season row.

### Mac

- [ ] **#492, arrow keys right to left.** With the Mac in Arabic, type in
  Search, press the left and right arrows on the results and on a series'
  season row. Expect the highlight to move to the item drawn on that side.
- [ ] **#493, Connect on the Mac.** Pick Pink for Dad and open Add a source.
  Expect Connect in the bar with a dark label on pink, not white.
- [ ] **#487, no app icon row.** Open Settings, Appearance. Expect Accent
  and no App icon row.
- [ ] **#495, guide filter.** With the large source, type in the guide's
  filter letter by letter. Expect each letter to narrow the grid with no
  spinning cursor.

### Apple TV

- [ ] **#482, passcode with the remote.** In Settings turn on Show adult
  content. Expect focus on the keypad and Cancel under it; type the passcode
  with the Siri Remote and the adult groups show. Open a locked group: the
  same keypad, also typed with the remote.
- [ ] **#482, an adult channel playing.** Turn Show adult content off while an adult
  channel plays. Expect the passcode prompt over the paused picture, and
  closing it plays the first channel the profile may watch.
- [ ] **#486, no rim at rest.** Press select on the picture. Expect the
  overlay's rows and Watch, favorite and Add to multi-view buttons with no
  thin light edge until they take focus.
- [ ] **#493, 80 pt edges.** Open Guide. Expect the channel column and the
  last half hour clear of both screen sides by the same margin as the
  overlay. In a source's settings, Save reads clearly, not white on white.
- [ ] **#485, accent.** Pick Teal for Dad. Expect progress bars, the guide's
  now line and badges in teal, and focus still the white lifted card.
- [ ] **#487, app icon.** In Settings, Appearance, App icon pick Amber.
  Expect the amber icon on the Home Screen with its parallax. Nobody has
  tried this on a simulator or a device.
- [ ] **#488, Search tab.** Expect Search as a magnifying glass tab, after
  Series and before Settings.
- [ ] **#458, back to the picked result.** In Search pick a series, then a
  movie, pressing Menu after each. Expect focus back on the result you picked
  each time, the query kept.
- [ ] **#471, TrueHD 7.1 through a receiver.** Play the film for ten minutes
  through a 7.1 receiver. Expect no clicks, and the receiver's speaker test
  layout matching: side sound from the sides, back sound from the back.
- [ ] **#472, green frames.** In the same film skip forward and back ten
  times. Expect no green flash. Play a Dolby Vision film with a HDR10 base
  layer: picture shows. A profile 5 film still shows wrong colors; note it.
- [ ] **#474, damaged channels.** Play a raw `.ts` channel on weak Wi-Fi.
  Expect short freezes on the last whole picture, not smeared blocks.
- [ ] **#474, picture after Home.** Play a raw `.ts` channel, press the TV
  button, wait a minute, open Antuna again. Expect the picture moving.
- [ ] **#475, Thread Performance Checker.** From Xcode with the checker on,
  play a raw `.ts` channel and the film. Expect no "waiting on a lower QoS
  thread" warning.
- [ ] **#495, posters and Search.** With the large source, move focus along a
  Movies row and type in Search. Expect sharp posters when a card lifts and
  results as you type without the keyboard lagging.

### Two devices on one iCloud account

- [ ] **#485, accent follows the profile.** Pick Teal for Dad on the iPhone.
  On the Apple TV expect Dad in teal within a minute and Main still Blue.
- [ ] **#482, the adult switch syncs.** Turn on Show adult content for Dad on
  the iPhone. On the Apple TV expect Dad's adult groups; Main still hides
  them. Turn it off on the iPhone while an adult channel plays on the Apple
  TV: the TV covers it with the passcode prompt.
- [ ] **#482, a group marked adult.** On the iPad mark a group Adult content
  in its settings. On the Mac expect it gone from Live and the Groups list
  saying how to show adult groups.

## One iPhone or iPad

- [ ] **add-app-intents 3.6, Siri phrases.** Open Antuna once with a source
  loaded, lock the iPhone, and say "Tune to <a channel name> in Antuna", then
  "Search Antuna", then, with a channel playing, "Add this channel to favorites
  in Antuna" and "Remove this channel from favorites in Antuna". Expect Siri
  to ask you to unlock for the tune and the search, then Antuna opens on Live
  playing that channel, or on Search. The favorite phrases answer without
  opening the app, and the channel shows up in, then leaves, Favorites.
- [ ] **add-player-controls-and-playback-errors 6.1 and add-playback-engine 8.3,
  Picture in Picture.** Play an HLS channel and swipe home. Expect a small window
  that keeps playing, with working play and pause. Close it, play a raw MPEG-TS
  channel (one whose link ends in `.ts`) and swipe home again: the same.
  Change channel from the window's controls if they offer it, then tap the
  restore button. Expect Antuna back on Live, playing the channel the window
  showed.
- [ ] **add-player-controls-and-playback-errors 6.2, background audio.** Play a
  channel, lock the iPhone and wait a minute. Expect the sound to go on and the
  lock screen to show the channel with play and pause. Call the iPhone from
  another phone: playback pauses, and plays again when the call ends. Unplug wired or disconnect
  Bluetooth headphones: playback pauses and stays paused.
- [ ] **add-player-controls-and-playback-errors 5.1, AirPlay.** With an Apple
  TV or AirPlay speaker on the network, tap the AirPlay button in the player and
  pick it. Expect the picture or sound to move there and the player to say
  "Playing on AirPlay" with the device name.
- [ ] **add-timeshift-catch-up-and-start-over 2.3, recording fails.** Fill the
  iPhone's storage until under 1 GB is free, play a channel and press pause,
  then play. Expect "Not enough free storage to rewind live TV" on the first
  pause, the picture frozen while paused, and live again on play. Free some
  space, play a channel, pause for a minute, then fill the storage while it is
  paused. Expect playback back at live without stopping and "Storage is full.
  Back to live TV" said once.
- [ ] **add-live-tv-on-iphone-ipad-mac 2.3, 20 000 channels.** On an iPhone 15
  with the large source loaded, open Live. Expect the first rows within one
  second of the tab appearing, and a five-second flick that does not stutter.
- [ ] **add-guide-on-iphone-ipad-and-mac 6.3, guide timings.** On an iPhone 15
  and an M1 iPad, with the large source and seven days of guide, open Guide.
  Expect the first rows within one second, and no visible hitch while scrolling
  across channels and days.
- [ ] **add-movies-and-series-browsing 2.5, library timing (iPhone).** On an
  iPhone 15 with a provider library of about 20 000 titles in 400 categories,
  open Movies. Expect the first shelves within two seconds.
- [ ] **add-search 2.5 and add-title-detail-and-episode-picker 6.1, Escape on a
  keyboard.** On an iPad with a hardware keyboard, press Command-F, type a few
  letters and press Escape. Expect the query cleared and the field closed. Open
  a movie from Movies, press Escape: back to Movies at the same scroll position.
  Open one from Search, press Escape: back to Search with the query kept.
- [ ] **add-keyboard-shortcut-menus 1.3, iPad menu bar.** On an iPad with a
  hardware keyboard, hold Command on Live, then pull the menu bar down from the
  top edge. Expect Playback and Go between View and Window, Go listing Live to
  Search on Command-1 to Command-5, and no Mute or volume items. Write what
  holding Command shows into the change's design.md.

## One Mac

- [ ] **add-app-intents 4.2, Shortcuts on the Mac.** In Shortcuts, run Tune
  Channel, Play Title, Open Search and Toggle Favorite once with Antuna closed
  and once with a channel playing. Expect Antuna to open on the channel, the
  title or Search, and Toggle Favorite to answer without bringing Antuna
  forward.
- [ ] **add-player-controls-and-playback-errors 5.1, Mac keys.** Play a channel
  in Live. Press M: sound off, M again: sound on. Command-Up and Command-Down:
  the volume slider moves.
- [ ] **add-multi-view 4.1, start on the Mac.** Right-click a channel in Live
  and choose the multi-view item, then press Command-Shift-M on another channel.
  Expect two tiles, the sidebar folded, and the window refusing to shrink below
  1024 points wide.
- [ ] **add-multi-view 4.2, tiles on the Mac.** With three tiles, click each one
  and press Option-Command-1 to Option-Command-3. Expect the selection and the
  sound to follow.
  Pick a channel in the list: it fills the selected tile. Double-click a tile:
  it fills the window, and double-click again goes back. Remove a tile, then
  leave multi-view: the remaining channel keeps playing in Live.
- [ ] **add-search 2.5 and add-title-detail-and-episode-picker 6.1, Escape.** Do
  the iPad keyboard item above on the Mac.
- [ ] **add-keyboard-shortcut-menus 3.7, Mac menus.** Open every item in Edit,
  View, Playback and Go on Live, the Guide, Search, a movie and multi-view.
  Expect titles that follow the screen (Pause or Play, Back 15 or Back 10,
  Find Channel, Filter Channels or Search) and dimmed items where the screen
  cannot use them. Click the video on Live, then press Space and Command-Down:
  the channel pauses and the volume goes down. With two windows, Space in the
  one on the Guide pauses nothing in the other.

## Apple TV

- [ ] **add-top-shelf 3.3, Top Shelf.** Install a signed build, watch two
  channels and part of a movie, then put Antuna in the top row of the Home
  Screen and highlight it. Expect the shelf to show the channels and the movie
  Antuna wrote, and selecting a tile to open Antuna playing it.
- [ ] **add-playback-engine 8.1, picture format.** Turn on Match Content in
  Settings, Video and Audio. Play an HEVC HDR10 channel. Expect the TV to switch
  to HDR, the info panel to name HEVC and HDR10 within two seconds, and a second
  HDR10 channel at the same frame rate to play without another mode switch.
  Repeat with an HLG channel if your provider has one.
- [ ] **add-playback-engine 8.2, surround sound.** With a receiver or soundbar
  that takes Dolby Digital Plus, play a channel with AC-3 and one with E-AC-3
  (Atmos if you have it), on an HLS channel and on a raw `.ts` channel. Expect
  the receiver's display to show Dolby Digital, Dolby Digital Plus or Atmos.
  With TV speakers only, the same channels play with sound.
- [ ] **add-playback-engine 9.3, 1080i50.** On an Apple TV 4K, play a 1080i50
  broadcast channel with fast motion, such as football. Expect smooth motion with
  no combing on moving edges. In Xcode's Instruments with the
  `se.codecrave.antenna` signposts, expect 50 frames a second shown.
- [ ] **add-playback-engine 10.1, switching speed.** On an Apple TV 4K (3rd
  generation) on Ethernet, record 50 channel changes on raw `.ts` channels and
  50 on HLS channels in Instruments. Expect half the raw switches within 1.0
  second and nine in ten within 1.5 seconds, and half the HLS switches within
  2.0 seconds.
- [ ] **add-tv-channel-overlay 1.3, overlay timing.** On an Apple TV 4K (3rd
  generation) with the large source, press select on the full-screen picture.
  Expect the channel rows within one second.
- [ ] **add-tv-guide-grid 2.5, guide timing.** Same Apple TV, seven days of
  guide. Open Guide in Instruments. Expect the first frame within one second and
  no hitch longer than one frame over 20 seconds of scrolling.
- [ ] **add-movies-and-series-browsing 2.5, library timing (Apple TV).** The
  same as the iPhone item, on an Apple TV 4K (3rd generation).
- [ ] **add-multi-view 6.1, four tiles for 30 minutes.** On each Apple TV 4K
  generation you have, and on an M1 Mac, run four tiles against the fixture
  server (`scripts/make-stream-fixtures.sh`) for 30 minutes and move the sound
  20 times on each tile. Expect no tile to freeze or drop out, the sound to move
  each time, and the "tile audible" signposts in Instruments to match the moves.
  This is the requirement `multi-view/four-tiles-hold-up-on-real-hardware`.

## iPhone and Apple TV on one iCloud account

- [ ] **add-iphone-as-setup-device 1.1, platform questions.** On the Apple TV,
  start onboarding and reach the QR card. Expect, and write down in the
  archived change's design.md: whether the iPhone shows a Handoff offer for
  Antuna in the App Switcher; whether, after Connect on the iPhone, the TV says
  the source arrived (SwiftData posted its CloudKit export); whether the link
  works without the associated domain in the TV's entitlements.
- [ ] **add-apple-tv-login-from-iphone 7.2, the login drop.** Run the "Only on
  devices" list in the archived change's design.md, Testing section: scan the TV's
  code with the iPhone camera (Antuna opens on "Sign in your Apple TV"), tap
  Send, and time it until the TV says the login arrived. Expect the source to
  load on the TV, the iPhone to say the login was picked up, and the QR code to
  scan from the couch. Record the times in that design.md.
- [ ] **add-apple-tv-login-from-iphone 6.1, Reduce Motion.** Turn on Reduce
  Motion in Accessibility on both devices and repeat the send. Expect the words
  "In progress" where a spinning ring would show, on the TV's card and on the
  iPhone's sending sheet. XCUITest cannot turn the setting on.
- [ ] **add-local-m3u-file-import 5.1, a file source on the Apple TV.** Import an
  `.m3u` file on the iPhone. Expect the Apple TV to list the source, show
  "Waiting for iCloud" until the file arrives, then load its channels and play
  one.

- [ ] **add-signing-capabilities 5.2, logins from before the shared group.**
  On an iPhone that has an Xtream source saved by a build from before
  `add-signing-capabilities`, install the current build on the iPhone and the
  Apple TV and open Live on the iPhone once. Expect the source's channels on
  the Apple TV within a few minutes, with no login asked for there, and the
  source still loading on the iPhone after a relaunch.
- [ ] **play-on-apple-tv 1.3, names and prompts.** Open Antuna on the Apple
  TV, then on the iPhone open a film and tap Play on. Write down in the archived
  change's design.md what name the TV shows in the menu (the TV's own name, or
  "Apple TV"), whether tvOS asked for local network access when Antuna opened,
  and whether the TV's banner says "From iPhone" or the iPhone's own name.
  Expect the iOS local network prompt right after that first tap and not before,
  and the usage text to name the Apple TV.
- [ ] **play-on-apple-tv 1.3, the device name entitlement.** Ask Apple for
  `com.apple.developer.device-information.user-assigned-device-name` for the
  iOS target. Until it is granted the TV's banner reads "From iPhone".
- [ ] **play-on-apple-tv 7.2, send over the home network.** With Antuna open
  on the TV, send a channel from the iPhone and time it from the tap until the
  TV starts to tune. Expect under a second, the "From Anna's iPhone" banner for
  four seconds, and the iPhone's "Playing on Living Room" bar. Record the time
  in the archived change's design.md.
- [ ] **play-on-apple-tv 7.2, one stream.** On a provider that allows one
  connection, play a channel on the iPhone, then send it to the TV. Expect the
  TV to play it, and the iPhone to open no stream while it browses Live and the
  Guide and starts films from their pages, which go to the TV.
- [ ] **play-on-apple-tv 7.2, play, pause and hand back.** While connected,
  pause from the bar, then pause with the Siri Remote. Expect each change on the
  other device within a second. Choose "Play on this iPhone" on a film; expect
  the TV to stop and the iPhone to play from the TV's place.
- [ ] **play-on-apple-tv 7.2, a closed TV and the iCloud queue.** With Antuna
  closed on the TV, send a film. Expect "Sent. Living Room plays it if Antuna
  opens there within a minute." with Cancel on the iPhone. Open Antuna on the TV
  within the minute; expect "Starts in 5" with focus on Cancel, and the film to
  start with no press on the remote. Send again and open the TV after more than
  a minute; expect no countdown. Repeat with the iPhone on mobile data while
  Antuna is open on the TV; expect the countdown within a minute.
- [ ] **count-down-play-on-requests, cancel.** Send to a closed TV and tap
  Cancel on the iPhone; expect "Canceled." and nothing on the TV when Antuna
  opens. With the TV counting down, tap Cancel on the iPhone; expect the banner
  to go. Press select on a countdown; expect it to stop and focus to go back.
- [ ] **count-down-play-on-requests, the network path.** With Antuna open on
  the TV, quit Antuna on the iPhone from the App Switcher, open it and send a
  channel within a few seconds. Expect the TV to start it at once, with no
  countdown. Put the TV to sleep, wake it, and send right away; expect the
  same. In Console, filter the `playOn` category for `sent through iCloud` to
  see why a send fell back.
- [ ] **play-on-apple-tv 7.2, a guest account.** From an iPhone on another
  iCloud account on the same Wi-Fi, try to send. Expect the TV not to be listed
  and the TV to show nothing.
- [ ] **play-on-apple-tv 7.2, restarts and leaving.** While connected, quit and
  reopen Antuna on the TV; expect the next send from the iPhone to work after one
  retry. Leave the house with the iPhone; expect the bar to go within ten
  seconds. Lock and unlock the iPhone at home; expect the bar to come back.

## Two devices on one iCloud account

Any two of iPhone, iPad, Mac and Apple TV, unless the item names them. Each
item ends on device B with nothing done there but waiting up to a minute with
Antuna open.

- [ ] **complete-source-management 2.1, sources.** On A, add an M3U source and
  an Xtream source. On B, open Sources and Settings. Expect both rows in the same
  order with name, type and status and no link, the M3U source loaded, and the
  Xtream source waiting for its login and then loading once iCloud Keychain
  delivers it.
- [ ] **add-sources-and-settings 4.1, delete.** On A, delete the Xtream source
  and confirm. On B, expect the source, its favorites and its channels gone.
- [ ] **fix-m3u-channel-ids 2.5, rewritten favorites.** Install a build from
  before `fix-m3u-channel-ids` on A, favorite three M3U channels, then install
  the current build on A and B. Expect each favorite once on both devices, not
  twice.
- [ ] **add-group-management 5.2, groups.** On A, hide a group, rename one, lock
  one and make a group of your own. On B, expect the same, with the locked group
  closed until you unlock it on B.
- [ ] **add-guide-sources-and-channel-mapping 5.5, guides.** On A, add a guide
  link, turn one guide off, reorder the guides and match one channel by hand. On
  B, expect the same guides, order and match, and the matched channel's
  programmes in the guide.
- [ ] **add-profiles 5.3, profiles.** On A, add a profile "Kids" and favorite a
  channel as Kids. On B, expect "Who's watching?" to offer Kids, and the favorite
  only under Kids.
- [ ] **add-programme-reminders 5.3, reminders.** On B, set a reminder on a
  programme later today. On A, expect it in Settings, Reminders.
- [ ] **add-watch-progress-sync 6.1, progress, My list and searches.** Use an
  iPhone, an Apple TV and a Mac on the account and an iPad signed out of iCloud.
  On the iPhone, watch half a movie, add a series to My list and search for
  something. Expect the Apple TV and the Mac to show the movie in Continue
  watching at the same point, the series in My list and the search in recent
  searches. Put the iPhone in Airplane Mode, watch more of the movie, and turn
  Airplane Mode off: the later position shows on the other two. The iPad keeps
  its own progress and shows none of it.

## Real purchase

TestFlight or a sandbox Apple Account, once the App Store record for every
platform exists.

- [ ] **add-paywall-and-entitlement 5.1, one purchase everywhere.** Buy the
  yearly subscription on the iPhone. Open Antuna on an iPad, a Mac and an Apple
  TV on the same Apple Account. Expect each to skip the paywall without a
  purchase or Restore. This is the requirement
  `paywall-and-entitlement/one-purchase-on-every-device`.
- [ ] **add-paywall-and-entitlement 5.2, Family Sharing.** On a device signed in
  to another member of the same family group, open Antuna. Expect it to open
  without buying. Family Sharing does not work in TestFlight, so this one waits
  for the App Store release.

## Owner setup, no device

- [x] **add-iphone-as-setup-device 1.2, publish the site.** Checked with curl on 2026-11-24. Set the repository
  variable `APPLE_TEAM_ID` to the ten-character team id, finish the AWS setup
  in `add-aws-hosting` task 1.4, and run the Infra workflow by hand. Expect
  `https://antuna.app/.well-known/apple-app-site-association` to serve
  the association file with the team id, and `/setup` to show the plain fallback
  page with no scripts, images or third-party content.
- [ ] **add-signing-capabilities 5.2, capabilities in the Developer portal.**
  Team `R767H5DB8H` is a personal team, which cannot sign iCloud, Push
  Notifications or Associated Domains. Until it is in the paid Apple Developer
  Program, put `ANTENNA_PAID_TEAM = NO` in `Config/Local.xcconfig`: device
  builds then sign without those capabilities and run without iCloud sync. After
  joining, set `DEVELOPMENT_TEAM` and the `APPLE_TEAM_ID` repository variable to
  the paid team's id if it differs, remove that line, and in Certificates, Identifiers & Profiles, under Identifiers, create the iCloud
  container `iCloud.se.codecrave.antenna`. Open the App IDs
  `se.codecrave.antenna` and `se.codecrave.antenna.tv` and turn on iCloud
  (CloudKit, with that container assigned), Push Notifications and, for
  `se.codecrave.antenna`, Associated Domains; Keychain Sharing needs no portal
  switch. Leave `se.codecrave.antenna.tv.topshelf` with App Groups only. Then
  in Xcode, with the team in `Config/Local.xcconfig`, build each scheme for a
  device once so automatic signing makes new profiles. Expect
  `codesign -d --entitlements - Antenna.app` to list the iCloud container,
  `aps-environment`, `keychain-access-groups` with
  `<team id>.se.codecrave.antenna.shared` and, on the iPhone app, the
  associated domain.
- [ ] **encrypt-synced-library, reset the development schema.** Before the
  first build with encrypted fields syncs, open CloudKit Console, pick
  `iCloud.se.codecrave.antenna`, and check the Production schema has no `CD_`
  record types. Then reset the Development environment. If Production has
  them, stop: the change's `design.md`, Decision 2, says what to do instead.
  Expect a device that synced before to upload its library again; if it logs
  export errors, delete the app on it and install it again.
- [ ] **add-signing-capabilities 5.2, CloudKit schema in production.** After a
  development build has synced every kind of record (a source, a favorite, a
  group change, a guide, a profile, a reminder, watch progress, an item in My
  list, a recent search, and a login sent to an Apple TV), open CloudKit
  Console, pick `iCloud.se.codecrave.antenna`, check the Development schema
  lists the `CD_` record types, `LoginDrop`, `PlayDevice` and `PlayRequest`,
  that every field of the `CD_` types and `deviceName`, `devicePublicKey` and
  `deviceKeyDate` on `PlayDevice` show as encrypted
  (source-management/the-synced-library-is-in-encrypted-fields), and choose Deploy Schema
  Changes to Production. Do this before each TestFlight or App Store build that
  adds a synced record type. Expect the Production schema to match, and a
  TestFlight build to sync between two devices.
