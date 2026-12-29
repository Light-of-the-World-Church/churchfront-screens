# Changelog

All notable changes to Churchfront Screens are recorded here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## Unreleased

### Added
- The library's search puts names first, best match on top, then songs with those words on a slide. Capitals, accents,
  punctuation and a space in a name don't matter.
- A screen whose display isn't connected has an amber dot, with what to check in its help. Over the pictures in Show, one
  line says when nobody sees what is live, because the outputs are off or the display is away.
- "Modify flow", a button next to a song's arrangement in the slide grid, opens the arrangement builder in one
  click, without opening the settings row first.
- Pictures dropped together become slides, one each in name order, fitted to the screen: on a slide they go after it,
  below the slides they go at the end, on a playlist header or placeholder they become a presentation there. One
  picture on a slide is still that slide's background.
- Media: select several items (Select, Select all, Command A, Command-click or Shift-click) and drag them together onto a
  presentation, a slide, a folder or a collection.
- Media: files dropped on a folder, at any depth, are copied into it. Nothing in the folder is replaced.
- A playlist can have a background: a picture or video behind every slide that has none of its own. Choose it under the
  playlist's name, drop one there, or right-click it in Media. A song's own background still runs through the song, a
  slide with a picture or video placed on it has nothing behind it, and what is played or cleared by hand during an
  item stays until the next one. Claude sets it with `background` in `create_playlist` and `update_playlist`.
- Playlist templates: right-click a playlist, Template, Save as template. A sheet asks what the template keeps (a
  header brings what is under it) and which header imported songs go under; the playlist itself stays as it is. New
  playlists start from the default template, dated for the next service time; "New playlist from template" picks
  another, or an empty one. Settings, General, Playlist templates chooses the default. A playlist named "Template"
  counts as one. Claude's `create_playlist` starts from the default template (or `template`, or `"none"`) and puts
  its items under the template's songs header; `update_playlist` can mark templates and choose that header
  (`songs_under`); `get_show` lists them.
- Claude finds the church's usual service in its recent and coming Planning Center plans (`planning_center`
  `find_template`), shows it, and asks what to import and whether to keep it as a template (`save_template`). Until
  there is a default template, an import that doesn't say what to bring imports nothing and asks first. `items`
  imports the songs and only the other items the operator picked.
- Songs go under the header the church uses for them, whatever it is called, not only "Worship".

### Changed
- Imported songs keep the plan's order: one sung after the message goes under Message when the playlist has that
  line, and a prayer or reading between two songs comes with them.
- Planning Center imports only the plan's songs by default, under the header the default template keeps for
  them, with the rest of the service from the template. A song that can't be made shows as a placeholder. Settings, General,
  Planning Center, "Import only the songs" brings back the whole plan; the assistant's import takes `songs_only` and
  `template`.
- Importing a Planning Center plan again updates its playlist in place (same playlist, same folder) while nobody has
  changed it. Once someone has, that playlist and its songs' flows stay as they are and the import makes a new one
  beside it, "(2)". The assistant's import takes `update` to put the plan's songs in the changed one instead.
- A Planning Center plan already held can be imported too. A plan id that isn't found is refused; it used to import the
  next plan instead.
- A new service from a Churchfront Director setlist starts from the default template when one is chosen, before a
  playlist named "Template" or last week's service. Its songs go under the template's songs header.

### Fixed
- Dragging a picture or video from the media bin no longer quits the app. The drag offered the item as a file URL
  but couldn't hand one out, and a drop target that asked for it hit CoreTransferable's "Expected URL" trap.
  Media bin items now hand out their file, to drops in this app only; other commands turn the drop down.
- Ending a stream could leave ffmpeg running and still sending: the sound input never ends by itself, and the
  stop waited behind a write that ffmpeg was no longer reading. ffmpeg now gets `-shortest`, the app's pipe ends are
  close-on-exec, and stopping sends SIGTERM after 3 s and SIGKILL after 6 s without waiting on the write queue.
- An old stream's ffmpeg exiting late could stop the stream that replaced it. Each stream has a number, and only
  the one running now can fail.
- A server that stops taking the stream (a half-closed connection) left the stream showing as live while nothing
  went out. After 20 s with nothing taken, the stream fails with that reason; the connector's status shows it as
  `stream_failed`.
- The destination is kept on this Mac, and Broadcast mode's destination list starts from it instead of YouTube
  (Custom RTMP when a custom address is set). The connector's `destination` sets both, and an unknown name is an
  error.
- A recording started in the same second as the last one (a stop and a start, or two starts) failed with "Cannot
  Save", because both had the same file name. The second file gets " 2" after its name.
- The media bin's Show filter on Video hid cameras and NDI sources, so Cameras and inputs looked empty. Live
  inputs count as video, and Cameras and inputs isn't filtered.
- Stream lower third: a long slide builds all the way. A scripture slide (a verse, its reference and its copyright
  line, about fifty words) froze on the stream part way in: the bar half up and only "For God" showing, for as long
  as the slide was live, while a two-line lyric built fully. The video outputs draw a building lower third frame by
  frame only until the build is over, and that end was counted for 12 words whatever the slide held (1.1 s, where
  this verse needs 2.9 s). They also stopped without drawing the finished frame, so when the main thread was busy
  as the slide went live (every screen laying out the long verse) the last frame drawn, from 0.3 s in, stayed up.
  The end is now counted from the words in the bar (each line's own build), and the output draws one more frame
  once the build is over, so the frame that stays is the finished one, shrink to fit applied. Lyrics build as
  before. Debug builds add the LTBUILD suite (also in BUGFIX): the stream's lower third design with a long verse
  and a lyric, through the output compositor, with the app free and with the main thread held for 1.2 s.
- Stream lower third: a four-line slide shows every line. The bar drew at most three lines of words, ended the third
  with an ellipsis, and shrank them to about a third of their size (about 26 px at 1080p) whatever the bar's height,
  padding or line size. Now every line is drawn at the line's own size, and Shrink to fit makes the words smaller
  only when they do not fit the bar: four lines in the stream's bar (278 px tall, 72 px words) draw at about 43 px,
  and at the full 72 px in a bar of about 430 px. With "Fit the bar to the words" on, the bar also grows taller to
  hold the lines at full size (it already fitted its width to them), up to the room above its bottom gap. Slides of
  one to three lines that fitted before look exactly as they did (the two-line pictures match pixel for pixel).
  Debug builds add checks to LTBUILD and BUGFIX (ltLines): the stream's design with a two-line and a four-line
  slide, as designed, with the bar fitted, and in a taller bar.
- Every screen moves to the slide that was clicked. Now and then a screen (the stream, the stage or a side screen)
  stayed on the last slide's words.
- A stage item that shows a website keeps its address through a relaunch.
- Churchfront Sync and the control servers (TCP, HTTP, Presentation API, RossTalk) keep trying a port another app
  holds, and come up by themselves once it is free.
- A website box has no sound, never takes the keyboard and only opens web addresses, never a file of this Mac.
- Delete and Command X no longer take away the slide the hall is looking at. In Show mode, where a click both picks a
  slide and puts it up, they do nothing but beep (the slide's own menu still deletes it, and asks); elsewhere the live
  slide stays.
- In Show mode the number keys run macros only while the macros can be seen, so a key brushed by accident does nothing.
- A looping music playlist whose files are all gone stops. It went round until the app quit.
- Plugging in or unplugging a display no longer shows the desktop for a moment on the others: the new window goes up
  over the old one. The pointer no longer stays hidden, or shown, after outputs open and close under it.
- The Mac and its displays stay awake while a display, a video card, NDI or Syphon is on, music plays, or a stream or
  recording runs.
- A damaged presentation file, or a damaged show.json, is reported and never saved over. A damaged presentation was
  left out without a word, and the next one with its name was written on top of it.
- A save that fails (a disk away or full for a moment) is tried again every ten seconds, not only at the next change.
- Restoring a backup whose folder can't be read is an error, not an empty library, and nothing is replaced when a
  backup of now can't be made first. Presentations that couldn't be read are counted. Daily backups and those made
  before a restore are kept apart, 30 of each.
- Quitting during a recording finishes its file first, and a recording is written so that a power cut costs ten
  seconds, not the whole file. One that failed is no longer logged as saved. A sound input that can't start says so
  every time, instead of recording in silence at the second try.
- Command Q works while a panel is open, and Cancel after the red button leaves the operator window as it was.
- Moving the video fader while a video fades in no longer lets the sound die away; a cut ends the fade out of what
  that player had before.
- A video resting on its last picture starts over when it is pressed again.
- A theme's background leaves together with its slide when a picture or video follows. It went first, a flash of black.
- An adjusted video that doesn't cover the frame leaves no trails around it.
- A lower third with no accent, or with no word build, stays that way after a relaunch.
- A lower third that fits its bar to the words measures them at the weight, and in the font, they are drawn in. A heavy
  weight, or a font this Mac doesn't have, made the bar too narrow and the words shrank inside it.
- Right-click a slide, Edit opens the editor on that slide.
- Deleting an effect or a section while one of its fields is active no longer quits the app.
- A MIDI message with no port chosen no longer quits the app when the MIDI page opens.
- Several files dropped on one slide no longer replace each other.
- Claude no longer opens the app by starting up or beginning a new chat. The connector (0.2.2) lists its tools from
  the open app, the copy saved last time, or a copy packaged with it; only using a tool opens the app.
### Added
- Language: the app's labels and help text can be German. Settings, General, Language picks English, Deutsch or
  the macOS language. Text comes from `Resources/Locales/<code>.json`, keyed by the English text, so another language is
  one more file.
### Changed
- Share the application name across the operator window, remote, connector and output labels.
### Fixed
- Two stage screens with the same name no longer crash the app when the assistant reads what's live.
### Fixed
- A countdown timer set to a huge number of minutes no longer crashes the app when its time is shown.
### Fixed
- The assistant can add a macro, overlay or other object with its own id written in lower case. It was refused with
  "it doesn't fit the stored shape", and an id already taken got that message instead of saying the id exists.
### Fixed
- The web remote's refusals of cross-site requests answer "403 Forbidden" instead of "403 Error".
- Media, a macro or a song section let go of over the desktop no longer leaves a "Churchfront Screens command" file there.
### Fixed
- Prevent a crash when deleting an item from the stage layout editor.

## 0.2.0 - 2026-12-01

### Added
- MIDI note map: notes select playlists and items, fire slides, clear layers and run macros.
- Presentation API: answers the requests documented for ProPresenter's network API on a port of its own, so
  playback and show apps built for that API can drive the app.
- Follow ProPresenter: shows the slide ProPresenter has live, read through its published API.
- `Tools/dev/run_selftests.sh`, contributor docs and a CI build.

### Changed
- Self-tests are compiled into debug builds only.
- The app's folders and NDI outputs use its name: a new library goes in Documents/Churchfront Screens, recordings in
  Movies/Churchfront Screens, and NDI outputs appear as "Churchfront Screens <name>". A Mac with an existing
  CueScreens folder keeps using it, so no library or recording moves. NDI receivers set up for "CueScreens <name>"
  need to pick the new source name once.
- NDI loads only the shared NDI runtime (installed from ndi.video; it comes with the free NDI SDK for Apple), not
  copies inside NDI's own apps. A Mac with only NDI Tools needs the runtime installed once. Screen Setup links to
  ndi.video next to the NDI output.
- The Chord Charts folder is the folder last picked a chart from, or Documents/Chord Charts, instead of a fixed
  company folder.
- The packaged app and the Claude connector include LICENSE and NOTICE; Settings, About opens them. NOTICE gives the
  KJV text's source and says it isn't public domain in the United Kingdom.
- CI runs the main self-test suite on every pull request.
- Release builds no longer carry the path of the folder they were built in.

### Security
- The new integrations are off in a new library, reach other computers only through Setup > Network, and can't be
  switched on by the Claude connector.
- The web remote keeps its password for the open tab only, not in the browser for good, and an address that gets the
  password wrong five times in a minute is refused for a minute.
- Churchfront Sync over UDP carries only playback position (song, section, transport). Cue and command messages,
  which act on the screens, need a TCP connection, since a UDP sender's address can be faked.
- Apps found on the network by Bonjour (Churchfront Sync playback apps, Churchfront Tracks show feeds) are judged by
  the address they reach, against Setup > Network, before anything they send is acted on or they get slide text.
  Apps on this Mac always pass, whether Bonjour finds them on loopback or the Mac's own network address.
- Changing Setup > Network closes open connections the new setting no longer allows (control ports, Sync and
  Churchfront Tracks).
- Network commands are refused when what they do would put another app's window or a camera on screen, however
  they're worded ("go to camera", a media bin item, a canvas command). Macros and text mappings set up here still can.
- Every connector tool that reads a file back to Claude (import, chord charts, audio timing, documents) asks first
  for a path outside the usual document folders.
- A macro or slide action Claude adds that sends RossTalk asks first, like HTTP, TCP, UDP and OSC. Every action type
  now says whether it sends off this Mac, so a new one can't be missed.
- The Churchfront Tracks address set by hand is the operator's setting; Claude can set it only with a yes.
- Sync, Churchfront Tracks and connector messages have a size limit, and Sync takes at most 32 connections.
- The web remote's password is kept in the keychain (moved from the app's preferences on first launch).
- Release builds ignore the Planning Center test settings (`CUESCREENS_PCO_BASE`, `CUESCREENS_PCO_TOKEN`), so
  Planning Center credentials only ever go to Planning Center.

## 0.1.0

- First public release.
