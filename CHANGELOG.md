# Changelog

## 2.2.0 (planned)

- **Omnibus:** Its channel and fallback-rendered logo arrive through automatic lineup updates; also bundle the official pixel-art logo as a transparent 96×96 PNG, matching the live lineup's 32×32 grid and colors exactly.
- **Spelunk:** Add a persistent SPelunk action to the full-screen channel overlay, above the program information panel. The remote `*` action jumps to a random channel; use it again to jump to another.

## 2.1.9

- **Guide browsing:** Keep the time cursor anchored to the browsed time while changing channels, prevent it from moving more than 30 minutes before live time, and show focus on the highlighted program rather than a separate cursor line. OK tunes the currently airing program or opens details and reminder actions for other listings; REW/FF page channel rows.
- **Christmas theme:** Add an evergreen-and-cranberry palette, glowing red, green and warm-white header lights, and gently falling snow. The introduction appears once, respects an existing theme choice, and never switches the viewer's choice back later. Christmas remains available in the theme picker.
- **Controls:** Use BROWSE for directional remote hints.

## 2.1.0 - November 29, 2026

- Bundle all 39 current channel logos as local PNGs, generated from Spelunkr's official lineup pixel rows and verified pixel-for-pixel against the directory artwork.
- Prefer a bundled PNG when available. For channels without a bundled logo, render the official pixel rows in the background, publish results incrementally so logos fill in as they are ready, and cache them on the Roku. New lineup channels can show their logo without waiting for a program update or bundled PNG.
- Match logo colors to Spelunkr's website renderer, including channel-specific shades and fixed palette tokens.
- Update the splash screen to display version 2.1.0 and show the live channel count in the directory subtitle.
- Update the in-app What's New panel and release metadata to 2.1.0.

## 2.0.0 - November 27, 2026

- Added ROBOT ROLL CALL on channel 205 to the official directory lineup. Its description, channel logo and live schedule are loaded through the same public Spelunkr data pipeline used by the other channels; it appears in the guide, directory, channel schedules, quick list, favorites and reminders.
- Kept guide and directory order aligned to channel dial numbers when the upstream lineup appends a new channel.
- Updated the splash screen and app version to 2.0.0.

## 1.9.9 - November 21, 2026

- New channel: COME ON DOWN on 302: Spelunkr's old luck and price shows (1950s to 1990s), with 1970s to 1990s commercials in its breaks. It's in the directory with its description and a SCHEDULE page, and shows in the guide, the quick channel list, favorites, reminders and the Channel Color theme like every other channel.
- What's new in Options lists it.

## 1.9.8 - November 17, 2026

- **Options:** Replay in the guide (the new OPTIONS button) opens Options: theme, favorites, settings, reminders, What's new and About Spelunkr.
- **Favorites:** mark the channel you're on in Options; a gold star shows on its logo in the guide, directory and quick list, and Left/Right in the quick list switch between all channels and favorites.
- **Weather (optional):** the current temperature and conditions in the guide header, with new icons. Enter a ZIP code, postcode or town for any country on a themed number pad or QWERTY keyboard; it refreshes every 30 minutes.
- **Settings:** start on the last channel, first favorite or first channel; 12- or 24-hour clock; guide preview with sound, muted or off; Scan speed; subtitles on or off (now on by default; a saved choice is kept); screensaver after 5, 15 or 30 minutes.
- **Preview and tuning:** a bigger 4:3 preview; a big outlined channel number while flipping (preview and full screen); a STAND BY card with a loading progress bar.
- **Themes:** Classic, Glass (frosted 3D panels in Spelunkr's colours), Neon (glowing outlines on a plain dark background) and Spelunkr Neon (Spelunkr's orange and blue as glowing light on near-black) and Channel Color (the whole guide takes the selected channel's colour and fades to the next as you move). The choice is remembered.
- **Channel schedules:** every directory card has a SCHEDULE button with the channel's next 24 hours, in local time.
- **Reminders:** OK on a program in a schedule sets a reminder. While the app is open, a card pops up 15 minutes before the program starts (OK tunes in, Back dismisses). Options lists reminders and can remove them all.
- **Quick channel list:** Replay while watching full screen lists every channel with what's on now. The video keeps playing until OK picks one; Back or Replay closes it. Up/Down still change channels as before.
- **What's new and About:** Options shows what changed in each version, and an About Spelunkr section covering the station, the Internet Archive and spelunkr.tv/about.
- **Scan:** stopping Scan keeps the page you're looking at. The first arrow press stops it with the cursor on the top channel, and Back, Play/Pause or OK no longer jump back to a channel that rolled off screen.
- New splash screen and home-screen icon (the S mark over the channel-logo collage); slimmer guide buttons along the bottom.

## 1.9.4 - November 14, 2026

- New channel: HENSHIN on 301, with Japanese commercials in its breaks.
- "Unofficial" is now on the splash screen, in the guide header, and in the app's name on the Roku home screen (Spelunkr TV Guide (Unofficial)), so it's clear this app isn't made by Spelunkr.
- Show 1.9.4 on the splash screen.

## 1.9.3 - November 13, 2026

- Subtitles from Spelunkr's own subtitle files: English lines for the tapes Spelunkr subtitles (today the Japanese channels WAKU WAKU, ROCKET PUNCH and OVATV, plus their commercials), drawn over the picture in full screen and kept in step with the video. A **CC** tag shows on the banner and info panel when a program has them. They start off; turn them on or off with **OK → Subtitles** while watching, and the choice is remembered. New subtitles Spelunkr adds appear without an app update.
- Live schedule updates, following the data rules Spelunkr set for TV apps: the app checks Spelunkr's small `live.json` once a minute and fetches the lineup again only when Spelunkr publishes a change, then rebuilds just the channels whose schedule changed. It identifies itself as `spelunkr-roku/<version>`.
- The full-screen banner shows what is on next and when it starts.
- Show 1.9.3 on the splash screen.

## 1.9.2 - November 12, 2026

### A guide that moves with the clock

- The listings scroll with time: a yellow now line stays half an hour into the three-hour window while the listings and half-hour time headings creep left, one whole pixel at a time (about every 12 seconds), so text stays sharp. A small yellow marker shows the now line in the time header.
- REW / FF in the guide look back or ahead half an hour per press, with a short glide. The header shows the time range being viewed; after 10 seconds without a time key the guide glides back to now. Scrolling channels while looking ahead keeps the time view.
- A program that started before the window shows its title from the window's left edge, after a small arrow, like the old cable guide channels.
- The now line splits every row: everything that has aired, left of it, is shaded darker, and everything still to come is bright. All programs share one color, so nothing to the right of the line looks dimmed.
- Time labels show only when they fit whole; the partial columns at the window's edges keep their divider and listings.
- The guide is one continuous list that wraps round, with no pages and no empty rows: 02 sits right under 600. Up/Down past the top or bottom row scroll the list one channel; Left/Right move it eight channels.

### Scan

- Play/Pause in the guide starts Scan: the listings roll up one channel every 4 seconds through the whole lineup, and every 45 seconds the channel at the top is featured in the preview and info panel, like the SCAN button on an old TV. The SCAN button in the footer turns orange and shows pause while it is on, and goes back to blue with play when it stops.
- Up/Down and Left/Right scroll by hand and pause the roll for 10 seconds; OK watches the featured channel; Play/Pause again or Back ends Scan. Scan stops after 4 hours without a button press.

### Easier to read

- Back-to-back short shows (under about 10 minutes) draw as one cell with the first title, the number of shows and their total time. RUBBER HOSE (400) no longer shows a row of empty boxes.
- Smaller program titles and running times, so more of each title fits.
- Info panel: NOW PLAYING sits beside the channel name; the description gets up to four lines and UP NEXT two.
- Directory and info panel text is measured and sized to fit its box, so long channel descriptions and NOW PLAYING titles show in full instead of ending in "...".
- The button hints along the bottom of the guide, directory, full screen and playback options are remote-button icons styled after the Roku remote (purple direction pad and OK, dark round rewind, play/pause, fast forward and back), each with one word. Status messages (loading, time view, roll paused) sit in the header, left of the clock.

### Playback

- Faster stream starts: the archive.org server and folder lookups run together, the preview opens sooner after you stop on a channel, the static clears faster, a failed direct link retries through archive.org after 1 second, and learned open times are kept between launches.
- Faster guide loading: the rows on screen load first; finished listings and program descriptions are kept between launches, so reopening the app within about an hour and a half needs no download or rebuild; downloads overlap with building the previous channel. Channels with commercials (up to 1,555 of them) build far faster: the commercial ranking and era lists are worked out once per commercial set and shared between channels, with the comparisons inlined.
- Tapes with very large indexes (12-38 MB on some TOONERTIA tapes) no longer restart over and over: a stream counts as stuck only when its buffer stops filling.
- Tapes the Roku player can't join live: a few SATURDAY MORNING tapes (YouCut edits with a microsecond timescale) can't be opened or jumped into past a point the Roku player computes from their length cut to 32 bits (36:26 into one 4-hour tape). Instead of NO SIGNAL, the tape plays from the furthest point it can reach, marked OUT OF SYNC on the playback banner.
- OK while watching full screen opens playback options: start the program from the beginning, go back to live, and choose what happens next: switch to the live program at its start, finish this program and then rejoin live, or stay delayed and keep playing the channel's lineup in order (station breaks included), like a DVR. Pausing while out of sync adds to the delay. Back returns to the guide; * is left to the Roku TV's own settings menu.
- Hide the Roku video player's built-in on-screen display (its clock, trick-play bar and loading bars). It is laid out for full screen even in the guide, and while a stream loaded its clock peeked out from behind the info panel at the right edge.
- The full-screen banner shows the channel's icon beside its number and name.
- Show 1.9.2 on the splash screen.

## 1.7.2 - November 11, 2026

- Add Play/Pause while watching full screen. A paused picture lets the Roku screensaver start (screensaver policy, 4.5). Resume rejoins the live broadcast; if the program changed while paused, the new one opens. Changing channel or leaving full screen clears the pause.
- Show PAUSED on the playback banner and add PLAY PAUSE to the full-screen hints.
- Show 1.7.2 on the splash screen.

## 1.7.1 - November 11, 2026

- Screensaver policy: after 5 minutes with no remote input on the guide, the live preview stops and shows "PREVIEW PAUSED · PRESS ANY BUTTON", so the Roku screensaver can start. The first button press only wakes the preview. Full-screen playback and the directory are unaffected.
- Show 1.7.1 on the splash screen; packages are named `v1.7.1`.

## 1.7 - November 11, 2026

Roku Channel Store certification fixes.

- Add deep linking. A launch or in-app deep link with `contentId` set to a channel id (`primetime`) or dial number (`8`, `300`) plays that channel full screen. Links that arrive before the lineup loads wait for it.
- Declare `rsg_version=1.3` in the manifest, as Roku requires from October 2026.
- Fire the `AppLaunchComplete` beacon once the guide is ready, or when it shows a lineup load error.
- Add memory monitoring: app memory warnings and low general memory events. On a warning the guide releases its preview stream unless you are watching full screen.
- Remove the deprecated `InitClientCertificates()` call; HTTPS uses the standard certificate bundle.
- Add home-screen focus icons at Roku's required sizes, 290×218 and 540×405.
- Show 1.7 on the splash screen.
- Add `docs/ROKU_CERTIFICATION.md`, a checklist of the Static Analysis findings and how each was fixed.

## 1.6 - November 10, 2026

- Add channel up/down while watching full screen. **Up** goes to the next higher channel and **Down** to the previous one, wrapping at either end, without going back to the guide. The new stream opens once flipping settles, so passing through several channels stays quick.
- Show "Tuning in..." on the playback banner while a new channel's listings load.
- Add `UP / DOWN  CHANNEL` to the full-screen hints; OK or Back now returns to the guide.
- Put the `*` on the DIRECTORY button itself instead of repeating DIRECTORY in the footer hints.
- Add `tools/release.py` to build the source 7z, with SHA-256 checksums for both downloads.

## 1.5

- Add the channel directory, opened with **Options (\*)** or the DIRECTORY button in the guide footer. Cards show each channel's dial, logo, name, REWIND tag, description, and tape and hour counts, read live from the lineup.
- Add a live NOW PLAYING line to every directory card. It follows the schedule as programs change; during a station break it names the program coming up.
- Make each directory card selectable: **TUNE IN** plays the channel full screen (waiting for its listings if needed), and **VIEW CHANNEL** selects it in the guide.
- Directory controls: arrows choose a card and button, REW/FF page, Back or * return to the guide. The preview stops while the directory is open.
- Remove the channel description from the guide's info panel; the channel icon and name stay.

## 1.3

- Add Orange Soda (34) and Waku Waku (300) with their logos.
- Widen the dial column so three-digit channels (100s–600s) show in full.
- Widen the name column so full channel names show, including COMPUTER CHRONICLES.
- Move the listings grid flush with the panel's right edge, using the empty space on the right.
- Show today's date next to the clock (for example `11/10   5:39 PM`).
- Center the CHANNEL heading over the dial and name columns.
- Show the version on the splash screen.

## 1.0

- First Roku release: Spelunkr's live channel lineup and listings in a classic TV-guide layout, three hours at a time.
- Wall-clock broadcasts: tuning in joins each program where it has reached, not at its beginning.
- Live preview with the channel-switch static effect, a `TUNING IN` timer and buffer percentage, and `NO SIGNAL` when a stream fails.
- Now and next program details, with descriptions and an elapsed-time display that follows the clock.
- Full-screen playback with an information banner and 10-second seeking.
- Automatic hand-off to the next program when a slot ends, in the preview and full screen.
- The website's station breaks: bumper and up-next cards, and vintage commercials on channels that run them.
- Faster stream starts: direct archive.org server lookups, live-point prediction from the file index, and drift correction back to the broadcast.
- Purple and orange guide styling drawn from the Spelunkr guide.
