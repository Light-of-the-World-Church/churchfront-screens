# Changelog

All notable changes to Churchfront Screens are recorded here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## Unreleased

### Added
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
- Several files dropped on one slide no longer replace each other.
- Claude no longer opens the app by starting up or beginning a new chat. The connector (0.2.2) lists its tools from
  the open app, the copy saved last time, or a copy packaged with it; only using a tool opens the app.
- Stream lower third: a four-line slide shows every line. The bar drew at most three lines of words, ended the third
  with an ellipsis, and shrank them to about a third of their size (about 26 px at 1080p) whatever the bar's height,
  padding or line size. Now every line is drawn at the line's own size, and Shrink to fit makes the words smaller
  only when they do not fit the bar: four lines in the stream's bar (278 px tall, 72 px words) draw at about 43 px,
  and at the full 72 px in a bar of about 430 px. With "Fit the bar to the words" on, the bar also grows taller to
  hold the lines at full size (it already fitted its width to them), up to the room above its bottom gap. Slides of
  one to three lines that fitted before look exactly as they did (the two-line pictures match pixel for pixel).
  Debug builds add checks to LTBUILD and BUGFIX (ltLines): the stream's design with a two-line and a four-line
  slide, as designed, with the bar fitted, and in a taller bar.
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
- Cameras: zoom works. Wider and Closer in Edit > Cameras, the + and − keys on a camera's picture, Claude's
  camera_move zoom and Follow a person's zoom (while the camera wasn't turning) sent a ContinuousMove with a PanTilt of 0, 0 beside the zoom, and the
  church's Tenveo cameras take that as a pan and tilt stop and ignore the zoom, so nothing moved. A zoom on its own now
  goes without the PanTilt (a pan still sends both axes). Stopping also had to change: those cameras take a Stop of
  pan, tilt and zoom as a pan and tilt stop and let a zoom run to the end of its range (their move timeout doesn't end
  it either), so every stop now sends a Stop of both and then a Stop of the zoom alone, which does stop it. A zoom
  let go while panning, or a pan let go while zooming, is stopped on its own before the next move. A zoom held while
  panning still sends both axes in one request; whether those cameras then zoom is not yet tried. Tried on Camera 1:
  zoom in and out start on press and stop on release. Show > Cameras cards get Wider and Closer too (held to zoom,
  dimmed while locked by the Show profile or while the camera isn't answering; zooming by hand ends Follow a person,
  as any move by hand does). Debug builds add checks to CAMERAS and SHOWCAMERAS (issue #125).
- Cameras: a PTZ camera's Upside down turns only its picture stream (Show and Edit camera cards, preset pictures,
  stills for Claude, what Follow a person reads) and keeps pan and tilt matching that picture. It never turns the
  camera's video input: the media layer, the video input layer, Stream, Stream NDI and every screen show the USB input
  as it comes, since the camera flips its own HDMI picture. The code never turned the input; the checkbox's tooltip and
  the connector's descriptions now say so. Debug builds add the same checks to CAMERAS (and so BUGFIX) and a new
  VIDEOINPUTS suite (CUESCREENS_VIDEOINPUTSTEST): with Upside down on, the switch macro puts the input live with no
  adjustment, it renders unturned on the video input and media layers, the frames match those with Upside down off,
  the preview is turned and moves go out as asked (issue #123).
- Show's right-column tab (Messages, Timers, Props, Macros, Cameras, Sync) reopens on the one last picked, between
  launches, for each Mac user. It always opened on Messages before: the tab was a fixed default that was never saved.
  The choice is kept by the tab's name, so dragging tabs to a new order keeps it. When the saved tab is not in the row at
  launch (Cameras with camera control off, Sync hidden), Show opens on the first tab in the operator's order, and a tab
  that leaves the row while open now shows that first tab too, not always Messages. get_now's view reports it as
  show_tab. Edit's tab and Show's lower panel tab were already kept between launches and are unchanged. Debug builds add
  tabsKept checks to BUGFIX.
- Cameras: on air now follows each camera's switch macro. A camera is on air when the input its switch macro plays is
  showing; the video input linked in setup is used only for a camera with no switch macro (or one that plays no live
  source). A live source the macro plays on the video input layer counts first; one it plays on the media layer
  counts only when there is none, so an NDI or window backdrop is never taken for the camera. Double-clicking Camera 1
  in Show > Cameras marked both cameras live: the two MS2109 dongles show up as "USB
  Video" and "USB Video 2", the links were crossed against what the (correct) macros play, and the sidebar never
  redrew when the dissolve ended, so the camera fading out kept its On air mark. On air now draws again as soon as a
  fade ends, so once a transition is over exactly one camera is live. When two cameras' macros play the same source,
  the one switched to last is on air. The same rule drives the cards, get_now, get_cameras, Follow a person and
  Claude asking before moving a camera. Where a camera's linked input differs from what its switch macro plays, Edit >
  Cameras shows a small warning triangle by Video input (the words in its tooltip), and get_cameras adds
  `switch_macro_input` and `input_note`. Debug builds add the owner's crossed setup to SHOWCAMERAS (and BUGFIX),
  on-air rules to CAMERAS, and CUESCREENS_CROSSEDCAMERASHOTSTEST (the tab before, during and after a double-click)
  (issue #118). TRACKING's angle-of-view checks now feed the tracker pictures at fixed steps on a test clock, so
  they no longer depend on how many pictures a busy Mac decodes.
- A video input another app is holding no longer quits Screens: the capture session is left stopped and the activity
  log says the input couldn't be opened (AVFoundation throws when a session starts with no camera in it; found when
  the Camera 2 only macro ran in a test copy while the installed app held the USB input).

### Connector
- get_cameras lists the PTZ cameras: whether camera control is on, each camera's address, video input, switch macro,
  travel time and speed, whether its login is saved (never the login), and whether it is on air. It moves nothing.
  get_now adds which cameras are on air when camera control is on. get_object and set_object take kind camera:
  Claude can rename a camera and change its travel time and speed, and remove one after the operator says yes;
  adding a camera, its address and picture stream, its video input and switch macro, and the setting cameraSettings
  (camera control on or off) are the operator's, read only from the connector. undo and take-back from the connector
  leave all of that as the operator set it: they never turn camera control on, bring back or take away a camera, or
  change a camera's address, video input or switch macro.
- metube download takes audio_only: a video's or a whole YouTube playlist's sound into a music playlist, as the
  YouTube tab's Audio only tick box does. Anything still downloading after nine minutes is picked up by asking again.
- The connector reaches the YouTube tab's videos as the tab's menu does: metube list numbers them, and play (on the
  media layer now), add (to the end of a service, as a slide) and remove (out of the tab, its file to the Trash, after
  the operator says yes) take a video by its number, title, YouTube id or link. The live command media <name> also
  finds a YouTube tab video by its title, since those are no longer in the media bin.
- undo list gives today's changes as Edit's Changes today popover lists them (who, what, when), and undo change takes
  back one of them, leaving later changes alone; when a later change touched the same things, the operator is asked.
- edit_slides takes a slide's Audience look (audience_look_id) and Advance at zero (advance_on_timer_id) by name as
  well as by id, and a wrong name lists the right ones.
- get_show's summary names the message styles; its media section adds the media bin's collections and the YouTube
  tab's videos.
- The connector's instructions describe the window as it is now: Show for running the service (its right column,
  the lower panel, GO LIVE) and Edit's tabs for setting it up (Slides, Design with Message styles and Brand, Macros,
  Timers, Messages, Props), countdown slides, going live by the clock with a macro, and never going live unasked.
  The live tool lists Design's message styles, transitions, brand and logo pages and its sidebar's sections, and says
  show mode on is the slide editor's Done; open says a slide number opens the slide editor. slide_actions no longer
  says macros are dragged onto slides in Show: they go on in the slide editor or from Edit, Slides' Macros drawer.
  Help, Remote commands lists edit's six tabs.

### Fixed
- Cameras: leaving a camera still is now ordered and waited for. When a camera's connection closes (removed, its
  address changed, camera control off, Check camera) a move or focus request still on its way lands first, then the
  stop goes out twice (each retried once); a camera that wasn't moving gets no stop, so a joystick move isn't cut
  short. Quitting waits for those stops, at most 1.5 seconds. The on-air watcher does nothing while camera control is
  off or there are no cameras. A typed camera port that isn't a port keeps the port it had instead of going back to
  8080.
- Cameras: a key held on the camera picture in Edit > Cameras can no longer leave a camera moving. The held keys
  are let go, and the camera stopped, when the window stops being key (Command-Tab, another window, an alert), the
  app stops being active, Command, Option or Control goes down, or the mouse goes down outside the picture (which
  also takes the keys away from it). "+" and "=" count as one key, as do "-" and "_", so a Shift change between press
  and release still stops the zoom. A teardown waits at most a second for a move or focus request still on its way,
  then sends the stops anyway. Move left and Move right in the Edit tab row's menu step past a hidden tab.
- Edit > Cameras looks: red is only for On air (a camera that doesn't answer is marked amber, here and on its
  picture), one On air mark per card, the controls box runs to the picture's bottom edge, the preset save button
  stays readable while it does nothing, cards show a hover, and the empty tab has its own New camera button.
- The connector's get_now (and get_show's live section) now reports a slide live on the announcements layer.
  It only read the slide layer, so an announcement showing over the media on an output looked like nothing was
  live, and an agent editing that slide couldn't tell it was on air. live.announcement now names its
  presentation (with its id, since a playlist can hold its own copy with the same name), slide, group, words
  and playlist item, as live.slide does; live.on_screens lists each enabled audience screen with the layers
  showing on it now (video, media, slide, announcements, props, messages); and get_now's selected_slide.on_air
  names the layers the open slide is live on. The get_now description changed, so the Claude extension's
  connector needs refreshing when this is installed.
- Downloads through MeTube save into a library on another disk again. The file MeTube sends arrives in the
  Mac's temporary folder on the start-up disk, and moving it straight onto the library's disk failed with
  "couldn't be saved in the folder YouTube", whatever the video's title. It is now copied into the YouTube
  folder under a hidden name first and swapped in from there. A video MeTube still lists whose file this Mac
  couldn't save is reported instead of being downloaded again, and a download is asked for again only when
  MeTube no longer has the file.
- When MeTube takes a link but no download comes of it, the YouTube tab and the connector now say why in a full
  sentence, with MeTube's own message when it gave one, instead of stopping at "MeTube didn't start a
  download." A download of the same video someone else started is followed to the end, a finished copy MeTube
  already had is brought in, and the app waits a few seconds for MeTube to list a new download before giving up.
- Taking a live looping deck out of its playlist no longer leaves it cycling the screens. Before, when the
  announcements on air (or a looping deck on the slide layer) had their playlist entry removed or replaced by a
  copy, their auto-advance ran on for a deck no longer in the service, flicking the media layer through its
  cards; Clear media only lasted until the next card. Now, whenever a live presentation's playlist item is
  removed, replaced or its playlist deleted, by any route (the sidebar, the connector's update_playlist and
  set_object), what is on screen stays put and its auto-advance and countdown advance stop; Clear media then
  stays clear. A reorder that keeps the item leaves the loop running. The connector's edit_playlist now turns
  down removing the live announcements' item, as it already did a live slide's.
- The Macros drawer in Edit > Slides (the grid button next to the clock) works again: drop a macro tile onto a
  slide in the slide strip, or onto the slide canvas, to add that macro to the slide's actions, the same as
  Actions > Add action. The slide under the pointer lights up with a plus while a tile is over it, a dropped
  slide is picked so its new action shows in the inspector, a macro is never added twice, and nothing runs or
  goes live on the drop. Show mode's slide-editing lock turns the drop down. The button's tooltip is "Macros".
- Adding a YouTube link that MeTube downloaded before no longer fails with "Already recorded in the download
  archive". A video already in the YouTube tab is found and picked; one MeTube still lists as finished is
  brought in from MeTube; one whose file was deleted on the server is asked for again with the MeTube preset
  named "redownload" (`{"download_archive": null}` in the server's YTDL_OPTIONS_PRESETS). If the server has no
  such preset, the tab says so in one line. Downloads are matched by the YouTube id in the link, so watch?v=,
  youtu.be and shorts links to one video count as the same video.
- Switching from Show to Edit opens the Slides canvas for the selected presentation and slide. With no
  selection, it starts with the first presentation in the service or library. Choosing slides, changing
  presentations and navigating the service in Edit leaves what is on air alone. Show closes the canvas.
  The editor's Done always returns to Show with the edited presentation selected and its slides in view, whether
  the editor was opened from Show or in Edit (Edit's Slides tab has no slide browser to go back to); it never sends
  a slide live. Edit as text applies changed words
  when leaving the editor. The connector's open tool takes a slide number in canvas order and get_now
  reports that number as canvas_n while editing.

### Changed
- Design's source list is a plain Mac source list. Every row is one line: a grey icon in one slot, then the name,
  with the full name in its help. The second lines and badges are gone: a theme's types are on its page (Default
  theme for), a lower third's looks and a message style's messages under Used by, a canvas's size under its name,
  and the show's transitions on the Transitions page. Only On air (red) and On stage stay, as one small dot and word
  at the row's end. Section headers are small grey titles with the + and the fold chevron at the trailing edge;
  the title still folds the section. Each + is labelled for what it makes. Selection is unchanged.
- Design's pages drop the sentences under their headings that explained the screen: Looks, Message style, Canvas,
  Transitions, a stage layout, and a lower third. Drag and snap hints moved to the help on the canvases they
  describe, and empty lists say None, No look or No message.
- Show's YouTube tab is where downloaded YouTube videos live: a grid of them with YouTube's thumbnail and title,
  no sidebar, searchable from the field at the top, with filters for the current service, sort and size. The same
  field takes a link, or words for the top YouTube match, and downloads in progress show as tiles in the grid.
  Click plays a video on the media layer once, holding its last frame; drag puts it on a slide; the menu adds it
  to the service, opens it on the web, shows the file or removes it. Downloads go to the library's Media/YouTube
  folder and no longer into the media bin. The connector's metube tool says when a video was already downloaded
  and lists the tab's videos (list).
- Show's Bibles tab is compact: versions and options on one row, the reference with Make slides, Add to service
  and Show now on the next, the verse preview below. The paragraph of instructions is gone, and no text is under
  11 points.
- Show's macro buttons no longer drag onto slides, and Edit > Macros' empty note no longer mentions dragging. Macros
  go onto a slide in the slide editor (Actions > Add action), or from the Macros drawer under Edit > Slides.
- Every screen moves to the slide that was clicked. Now and then a screen (the stream, the stage or a side screen)
  stayed on the last slide's words.
- Scrolling a playlist's slides no longer springs back or gets stuck partway, which left the sidebar as the only way
  to move to another section.
- Clicking an item in the sidebar goes to it even right after a mouse-wheel scroll, when the click used to be ignored.
- A slide show changing slides by itself no longer pulls the view back while you scroll through other songs. Clicking
  a slide, pressing Next or picking an item in the sidebar follows the live slide again.
- The macro editor in Settings no longer starts under the window's title bar, which cut off the search field, the
  macro's name, color and Run it now, and the top of the list of steps to add.
- Words with chords above them follow the stage item's text position; they always sat at the top left.
- A lower third with no accent or no word build, and a picture box with no border, stay that way after a relaunch;
  they came back with the default ones.
- A look's stream settings (the scripture lower third and the sermon picture box) are kept when the library is
  read again; they were dropped at every launch, so they seemed to vanish after an update.
- Installing an update no longer stops at the Quit question, so an overnight install finishes by itself.
- When the library's settings file can't be read at launch (for example, macOS has not yet allowed a new build to
  use the Documents folder), the app says so instead of quietly starting on the starting looks and themes.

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
### Fixed
- Dragging a picture or video from the media bin no longer quits the app. The drag offered the item as a file URL
  but couldn't hand one out, and a drop target that asked for it hit CoreTransferable's "Expected URL" trap.
  Media bin items now hand out their file; other commands turn the drop down.
- ffmpeg stopping while frames were still being sent to it (a failed stream, a lost server) could end the whole
  app with SIGPIPE. The app now ignores SIGPIPE and the stream's pipe reports the error instead, so the stream
  shows as failed and everything else keeps running.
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
### Fixed
- A recording started in the same second as the last one (a stop and a start, or two starts) failed with "Cannot
  Save", because both had the same file name. The second file gets " 2" after its name.
### Fixed
- The media bin's Show filter on Video hid cameras and NDI sources, so Cameras and inputs looked empty. Live
  inputs count as video, and Cameras and inputs isn't filtered.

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
