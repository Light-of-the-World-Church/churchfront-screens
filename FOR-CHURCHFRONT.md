# For Churchfront: what is here, and how to take it

Thank you for sharing Churchfront Screens. This repository is the version one church in Bulgaria made of it for its own hall
(an LED wall of 5120 x 1536, a stage TV, a foyer TV and a stream). **Take anything that is useful to you.** It is under the same
Apache License 2.0 as yours, there is no need to ask, and nothing here has to be taken whole.

It starts from your 0.2.0, commit `cd7c99b`. The branch `main` here follows yours, untouched; our version is the branch `screens`.

## Ready to merge: one repair per branch

Each branch starts from your commit and changes one thing. Each repair has its own self-test and a line in `CHANGELOG.md`. None of them
needs anything else from this repository, and none has our name or colours in it.

| Branch | What it repairs | Your issue |
|---|---|---|
| `fix/stream-program-quits` | **Go Live could close the whole app.** When ffmpeg quits at once (a wrong key, no network) the app was still writing to it, and macOS ends a program that does that. Now the stream stops and says why. | probably 40; its report has no crash log, so we can't be sure. Pull request [45](https://github.com/Churchfront/churchfront-screens/pull/45) |
| `fix/far-jump-freeze` | **The app stopped answering after a far jump** in a long playlist. A lazy grid inside a lazy stack kept changing its guesses of the heights. Now every place is worked out before anything is drawn. | 39; pull request [44](https://github.com/Churchfront/churchfront-screens/pull/44) |
| `fix/picture-memory` | **Memory grew all through a service.** Every picture shown stayed in memory, at full size, until the app quit. Now the ones asked for lately stay, up to a set size. | pull request [42](https://github.com/Churchfront/churchfront-screens/pull/42) |
| `build/older-tools` | **It builds with Xcode 16 too** (Swift 6.0, macOS 15 SDK). The two features that need the macOS 26 SDK are left out of such a build. Nothing changes with Xcode 26. | – |

To look at one, or to take it:

```sh
git remote add screens-bg https://github.com/Light-of-the-World-Church/churchfront-screens.git
git fetch screens-bg
git diff cd7c99b screens-bg/fix/far-jump-freeze      # what it changes
git merge screens-bg/fix/far-jump-freeze             # or cherry-pick its single commit
```

The first three are open as your pull requests 45, 44 and 42, in this order.

## On `screens`: larger things, by part

On `screens` these live side by side, and nearly every text goes through `L10n.t(...)`, so a plain diff of it is long. The new files
are easy to read on their own. **If you want one of these, tell us which in your
[issue 43](https://github.com/Churchfront/churchfront-screens/issues/43), and we will separate it onto your code** as above.

| What | Where to look | Notes |
|---|---|---|
| **A Bible in any language** from a file: USFM, OSIS, USFX, Zefania, OpenSong, a table or plain text | `Bible/BibleImport.swift`, `BibleShelf.swift`, `BibleBooks.swift` | Your issue 28. No Bible is included here |
| **Other languages** for the app and the phone remote | `Model/Localization.swift`, `Resources/Locales/bg.json` (3136 texts), `de.json` (1284) | Builds on your pull request 19 and its German file. English stays the main one |
| **Screens and slides of any shape** | `Render/SlideRender.swift`, `Output/FrameCompositor.swift`, `UI/CanvasEditor.swift` | Words kept to a 16:9 middle on our wall |
| **Choosing media from a searchable list** instead of a menu | `UI/MediaChooser.swift` | With 4790 files the menus held the window for a quarter of a second at each slide |
| **A bar that is measured once** | `UI/FirstThatFits.swift` | Replaces `ViewThatFits` in the top bar, which measured every version of it at each slide |
| **Syphon out** | `Output/SyphonOutputs.swift`, `Sources/SyphonBridge` | Syphon has its own BSD license. One file of it is repaired: `SyphonCFMessageReceiver.m` |
| **A screen that runs on its own** (a foyer TV) | `Engine/Canvases.swift`, `Engine/Live.swift` | Songs and Clear all leave it alone |
| **Whole-slide templates, picture effects, drawn paths, objects arriving one by one** | `Model/SlideTemplates.swift`, `Model/MediaEffects.swift`, `UI/PathEditor.swift`, `UI/LookControls.swift`, `Render/Outlines.swift` | |
| **A church's own name, logo and colours** | `Model/ChurchBrand.swift`, `UI/BrandSettings.swift` | A layer over the standard look; one button brings the standard look back |
| **The rest of ProPresenter's published network API** | `Control/PresentationAPIHall.swift` | From openapi.propresenter.com |
| **Songs that keep their exact ProPresenter look** | `Import/ProPresenterLook.swift`, `Render/ExactText.swift` | Please read "Before you take it" |
| **Plays**: a cue desk for stage plays, inside the window | `UI/ScenesMode.swift` | Shows our separate program, Stage Play Console |

Paths are under `Sources/CueScreens`. Every file we changed or added is listed in [CHANGES-SCREENS.md](CHANGES-SCREENS.md), and in the
code our changes are marked "Ours".

`screens` also has the pull requests that were open on your repository (5, 7 to 22, 25, 27, 33, 34, 35, 37 and 38), with their authors
kept in the history. They are their work, not ours.

It also has repairs from three other churches' copies of your app, taken in December 2026. They are worth a look too:
`andrewgribben/churchfront-screens`, `JoelFernandez0306/churchfront-screens` and `danielb56/churchfront-screens`. What we took from each
is in [CHANGES-SCREENS.md](CHANGES-SCREENS.md) and, line by line, in `CHANGELOG.md`; the checks are in `SelfTests/TakenSelfTest.swift`.

## How it was tested

**The branches**, each on your commit (with `build/older-tools` merged in, because this Mac has no Xcode 26, and with test copies kept
silent and out of sight):

| | Your self-tests with the new ones | The new check on your code as it was |
|---|---|---|
| `fix/stream-program-quits` | 220 of 220 | the app is ended by signal 13 (SIGPIPE) |
| `fix/picture-memory` | 222 of 222 | not run: it measures a part that is new |
| `fix/far-jump-freeze` | 90 jumps, no freeze, longest wait 0.38 s | fails: the live slide stays out of view after 5 jumps. The freeze itself did not come in that run; it does not come every time |
| all four together | 226 of 226, and the 90 jumps | |

They merge with each other cleanly, except for the lines in `CHANGELOG.md`: keep both.

The four together were also built on GitHub with **Xcode 26.6** by your own `build.yml`: debug and release builds, the app bundle, the
connector check, and the self-tests, 226 of 226. Alone, the same passed for
[`fix/stream-program-quits`](https://github.com/Light-of-the-World-Church/churchfront-screens/actions/runs/52496675989),
[`fix/picture-memory`](https://github.com/Light-of-the-World-Church/churchfront-screens/actions/runs/52496676451) and
[`fix/far-jump-freeze`](https://github.com/Light-of-the-World-Church/churchfront-screens/actions/runs/52496678224).

**The whole of `screens`**, as it is now, on our Mac (a debug build, Swift 6.0): your suite with our additions 369 of 369, ours 227 of 227,
the repairs from other churches' copies 42 of 42, the play console 22 of 22, and the 90 far jumps with no freeze. Fourteen things broken
on purpose were all caught. On GitHub, with Xcode 26.6 and macOS 26, by your `build.yml`:
[373 of 373](https://github.com/Light-of-the-World-Church/churchfront-screens/actions/runs/52513730716), and the release build and the app
bundle.

Before pull request 34 and those repairs were added:

- Built on GitHub with Xcode 26.6 in the same way: self-tests 286 of 286.
- On our Mac, built with optimization: your suite with our additions 285 of 285, ours 227 of 227.
- 90 far jumps in a long playlist, with no freeze.
- 120 different pictures and videos one after another: 1.1 GB of memory with the ceiling, 3.9 GB without it.
- 20 minutes of a pretend service with the church's whole library (272 presentations, four screens through Syphon): no errors, and
  memory did not grow.

**Not tested yet:** real displays, DeckLink, NDI and sound in the hall, and a volunteer running a real service. The
copy we use here is built with Swift 6.0 and the macOS 15.2 SDK, because this Mac has no Xcode 26.

## Before you take it

- **Your rule about other companies' software.** `Import/ProPresenterMedia.swift` and parts of `ProPresenterLook.swift` read files
  from the church's own ProPresenter folder (media playlists, themes) whose format is not published. Your `CONTRIBUTING.md` asks
  to talk about that first, so leave them out unless you decide otherwise.
- **DeckLink headers** are included here, taken unchanged from OBS Studio. Their own license, at the top of each file, allows it. You
  ask developers to download them, and the branches above leave that as it is.
- **What is only ours:** the name, the mark and the icon (`Sources/ScreensIdentity`, `Resources/AppIcon.icns`, `CueScreensLogo`
  in `UI/Style.swift`). Please leave those here. "Churchfront" is your trademark, and we use it only to say where this comes from.
