import SwiftUI
import AppKit
import ScreensIdentity

typealias AppIdentity = ScreensIdentity.AppIdentity

/// One executable, three jobs: the app; `--screens-engine`, which draws the outputs;
/// and `--screens-guard`, which keeps the engine running.
@main
enum Launch {
    static func main() {
        let args = CommandLine.arguments
        // Before any branch: the screens engine draws the slides in its own process and needs Figtree too.
        BundledFonts.register()
        // Ours (issue 40): ffmpeg, a Companion or a remote going away while we write to it must be an error, not the end of the app.
        signal(SIGPIPE, SIG_IGN)
        if args.contains("--screens-guard") { runScreensGuard() }
        if args.contains("--screens-engine") { ScreensEngine.run() }
        CueScreensApp.main()
    }
}

struct CueScreensApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var delegate

    init() {
        Migration.runOnce()
        // Ours: the very first time the sound is off, until the operator turns it on (the hall's speakers may be on this Mac).
        if Bundle.main.bundleIdentifier?.hasPrefix(AppIdentity.bundleID) == true { UserDefaults.standard.register(defaults: ["mixMainMute": true]) }
    }

    var body: some Scene {
        Window(AppIdentity.name, id: "main") {
            MainView()
                .connectorConfirmations()   // claude asks before deleting
                .background(CloseAsks())    // the red button asks first, and Cancel leaves the window as it was
                .preferredColorScheme(.dark)
                .frame(minWidth: 1180, minHeight: 720)
        }
        .defaultSize(width: 1680, height: 930)
        .windowStyle(.hiddenTitleBar)
        .commands { CueScreensCommands(); EditCommands() }

        Window(L10n.t("Screen Setup"), id: "screens") {
            ScreenSetupView()
                .preferredColorScheme(.dark)
                // Fill the window: with contentSize the page would otherwise sit at its ideal width, centred.
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                // Same cap as the page (980 pt, ScreenSetupView): any wider and the page sits centred with empty bands.
                // Taller is fine: more screens without scrolling.
                .frame(minWidth: 860, maxWidth: 980, minHeight: 640)
        }
        .defaultSize(width: 980, height: 820)
        .windowResizability(.contentSize)

        // Looks, Themes and Stage, side by side in their own window.
        Window(L10n.t("Looks, Themes and Stage"), id: "design") {
            DesignView()
                .preferredColorScheme(.dark)
                .frame(minWidth: 980, minHeight: 620)
        }
        .defaultSize(width: 1320, height: 860)

        // Help > CueScreens Help (the item only said help isn't available).
        Window(L10n.t("\(AppIdentity.name) Help"), id: "help") {
            HelpView().preferredColorScheme(.dark)
        }
        .windowResizability(.contentSize)

        Settings {
            SettingsView()
                .preferredColorScheme(.dark)
                .frame(minWidth: 1120, idealWidth: 1220, minHeight: 640, idealHeight: 840)   // room for the sidebar and a screen card
        }
        .windowResizability(.contentMinSize)     // the stage editor and mappings want room
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ note: Notification) {
        MainActor.assumeIsolated {
            if TestCopy.unseen { TestCopy.hide() } else { NSApp.setActivationPolicy(.regular) }
            _ = Store.shared
            ScreensEngineLink.shared.start()        // before the outputs: the engine draws them
            OutputWindows.shared.sync()
            AudioOutput.shared.start()              // the sound on the chosen output (Dante Virtual Soundcard)
            AppLaunch.startServices()
            KeyControl.shared.install()
            Watchdog.shared.start()
            StayAwake.shared.start()
            Quitting.watch()
            if !TestCopy.on {
                Backups.shared.start()               // slides and settings, daily
                let gone = MediaCheck.missing().count
                if gone > 0 { Live.shared.log(L10n.t("Media: \(gone) file\(gone == 1 ? " is" : "s are") missing. Settings, Library and Backups.")) }
            }
            #if DEBUG
            // Development self-tests (Sources/CueScreens/SelfTests), each run only when its CUESCREENS_*TEST variable is set.
            ToolSelfTest.runIfAsked()
            EngineSelfTest.runIfAsked()
            ToolSelfTest.editorTestIfAsked()
            ToolSelfTest.viewTestIfAsked()
            ToolSelfTest.clipTestIfAsked()
            ToolSelfTest.cueStackTestIfAsked()
            FullScreenSelfTest.runIfAsked()
            ToolSelfTest.meterTestIfAsked()
            BugfixSelfTest.runIfAsked()
            BugfixSelfTest.lowerThirdBuildRunIfAsked()
            MacKeysSelfTest.runIfAsked()
            BuildsSelfTest.runIfAsked()
            LibrarySelfTest.runIfAsked()
            BundleSelfTest.runIfAsked()
            HallScreensSelfTest.runIfAsked()      // ours
            JumpSelfTest.runIfAsked()             // ours
            OursSelfTest.runIfAsked(); TakenSelfTest.runIfAsked(); ScenesSelfTest.runIfAsked(); ServiceSelfTest.runIfAsked(); ShotsSelfTest.runIfAsked()             // ours
            #endif
        }
        // Test copies stay in the background, behind the operator's work.
        if !TestCopy.unseen {
            NSApp.activate(ignoringOtherApps: true)
        }
        DispatchQueue.main.async { MainActor.assumeIsolated { WindowSize.fitOnFirstLaunch() } }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ app: NSApplication) -> Bool { true }

    /// Asked every time CueScreens quits, as CueStack does: Cancel is
    /// the default, so a stray Return keeps the screens up. It says what goes
    /// dark when something is showing. Test runs quit without asking.
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        if TestCopy.on {
            return .terminateNow
        }
        if ScreensEngineLink.relaunching { return .terminateNow }     // Relaunch: the screens hold
        return MainActor.assumeIsolated {
            let live = Live.shared
            var showing: [String] = []
            if live.slide != nil { showing.append("slides") }
            if live.announcement != nil { showing.append("announcements") }
            if live.media != nil { showing.append(L10n.t("media")) }
            if live.audio != nil { showing.append("music") }
            if !live.props.isEmpty { showing.append(L10n.t("overlays")) }
            if live.message != nil { showing.append(L10n.t("a message")) }
            let a = NSAlert()
            a.messageText = L10n.t("Quit \(AppIdentity.name)?")
            a.informativeText = showing.isEmpty
                ? L10n.t("Your library is saved.")
                : L10n.t("The screens are showing \(ListFormatter.localizedString(byJoining: showing)), and they'll go dark. Your library is saved.")
            if Broadcast.shared.recording { a.informativeText += " " + L10n.t("The recording stops, and its file is finished first.") }
            if Quitting.panelOpen { a.informativeText += " " + L10n.t("The panel that is open closes unfinished.") }
            let cancel = a.addButton(withTitle: L10n.t("Cancel"))
            let quit = a.addButton(withTitle: L10n.t("Quit"))
            cancel.keyEquivalent = "\r"
            quit.keyEquivalent = ""
            // Quit is drawn as the destructive choice, never the blue default, so Return keeps the screens up
            // (Quit showed as the default).
            quit.hasDestructiveAction = true
            a.window.defaultButtonCell = cancel.cell as? NSButtonCell
            cancel.setAccessibilityLabel(L10n.t("Cancel"))
            quit.setAccessibilityLabel(L10n.t("Quit \(AppIdentity.name)"))
            NSApp.activate(ignoringOtherApps: true)
            return a.runModal() == .alertSecondButtonReturn ? .terminateNow : .terminateCancel
        }
    }

    func applicationWillTerminate(_ note: Notification) {
        Store.shared.saveNow()
        MainActor.assumeIsolated { Broadcast.shared.finishForQuit() }        // a recording's file is finished first
        LibraryLock.release()                       // the next Mac opens it without a warning
        // Quit stops the screens engine too; Relaunch leaves it holding the screens.
        MainActor.assumeIsolated { ScreensEngineLink.shared.quitAll() }
        MainActor.assumeIsolated { NDIOutputs.shared.closeAll(); DeckLinkOutputs.shared.closeAll(); LightsShareOutputs.shared.closeAll(); SyphonOutputs.shared.closeAll() }
        // The connector's bridge file goes with the app, so helpers never dial a dead port.
        MainActor.assumeIsolated { MCPBridge.shared.stop() }
        MainActor.assumeIsolated { ScenesDesk.shared.quit() }      // ours: only a desk server started from here
    }
}

/// The first time the app opens, the operator window fills the usable area of
/// its screen (not macOS full screen, which would hide the menu bar and move
/// the app to its own Space). After that, macOS restores whatever size the
/// operator left it at.
@MainActor
enum WindowSize {
    static func fitOnFirstLaunch() {
        let key = "fittedToScreen"
        guard !UserDefaults.standard.bool(forKey: key) || ProcessInfo.processInfo.environment["CUESCREENS_FIT"] != nil,
              let w = NSApp.windows.first(where: { $0.title == AppIdentity.name }),
              let screen = w.screen ?? NSScreen.main else { return }
        w.setFrame(screen.visibleFrame, display: true, animate: false)
        UserDefaults.standard.set(true, forKey: key)
    }
}

/// Keys the operator uses without reaching for the mouse. Ignored while a
/// text field has focus.
@MainActor
final class KeyControl {
    static let shared = KeyControl()
    private var monitor: Any?

    func install() {
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            MainActor.assumeIsolated { KeyControl.shared.handle(event) ? nil : event }
        }
    }

    static let arrows: Set<UInt16> = [123, 124, 125, 126, 116, 121]               // arrows, page up, page down

    func handle(_ e: NSEvent) -> Bool {
        // The clear keys work whatever has focus and whichever window is in front:
        // they are how an operator takes the screens down in a hurry.
        if !e.modifierFlags.contains(.command), let clear = Self.clearKeys[e.keyCode] {
            Live.shared.perform(clear, source: "key")
            return true
        }
        // Ours: in Plays every key is the desk's (the space bar is its GO), never this app's slides.
        if UIState.shared.mode == .scenes { return false }
        // While a presentation is open for editing, keys belong to the editor, never to live output.
        if UIState.shared.editing { return false }
        if e.modifierFlags.contains(.command) { return slideClipboard(e) }
        // In a text box: typing goes to the box. Only an empty box gives up
        // the arrow keys, so a cursor left in a search box doesn't stop them
        // moving the slides.
        if let t = e.window?.firstResponder as? NSTextView {
            guard Self.arrows.contains(e.keyCode), t.string.isEmpty else { return false }
        } else if let r = e.window?.firstResponder, r is NSText {
            return false
        }
        // Only the operator window drives slides, not Settings or a sheet.
        guard e.window?.title == AppIdentity.name || e.window?.identifier?.rawValue.hasPrefix("main") == true else { return false }
        let live = Live.shared
        if [51, 117].contains(e.keyCode), e.modifierFlags.intersection([.shift, .option, .control]).isEmpty {
            return slideCommand("delete", in: e.window)                                 // Delete, Forward Delete
        }
        switch e.keyCode {
        case 124, 125, 49, 121: next(); return true                                   // right, down, space, page down
        case 123, 126, 116: live.perform(.previous, source: "key"); return true      // left, up, page up
        default: break
        }
        // In Show mode the number keys run the macros, in the order the operator panel numbers them, and only while the
        // macros can be seen: a number brushed by accident does nothing the operator can't see coming.
        if UIState.shared.showMode, OperatorPanel.showing, e.modifierFlags.intersection([.shift, .option, .control]).isEmpty,
           let ch = e.charactersIgnoringModifiers, ch.count == 1, let d = Int(ch),
           let m = OperatorPanel.macroForKey(d == 0 ? 10 : d, in: Store.shared.show) {
            live.perform(.macro(m.id), source: "key")
            return true
        }
        // A letter jumps to the group that starts with it: C chorus, V verse, B bridge.
        if let ch = e.latinKey,
           let group = Self.hotkeys[ch] {
            live.perform(.triggerGroup(name: group), source: "key")
            return true
        }
        return false
    }

    /// Next, from the keyboard: the presentation that is open.
    /// When another one is live, Next starts the open one at
    /// its first slide instead of stepping the live one.
    private func next() {
        let live = Live.shared, ui = UIState.shared, store = Store.shared
        if let id = ui.presentationID, live.slide?.presentationID != id, live.slide != nil,
           let p = store.presentation(id), p.kind != .announcement,
           let first = p.ordered().first(where: { $0.slide.enabled })?.index {
            if let pl = ui.playlistID, let item = live.itemIndex(of: id, in: pl, near: ui.itemIndex) {
                live.perform(.triggerPlaylistItem(playlist: pl, item: item, slide: first), source: "key")
            } else {
                live.perform(.triggerSlide(presentation: id, index: first), source: "key")
            }
            return
        }
        live.perform(.next, source: "key")
    }

    /// Command-C, Command-X, Command-V and Command-D on the slide grid, outside the editor.
    /// Text boxes keep their own copy and paste: only when nothing is typing.
    private func slideClipboard(_ e: NSEvent) -> Bool {
        let mods = e.modifierFlags.intersection([.command, .shift, .option, .control])
        guard mods == .command, let key = e.latinKey, ["c", "x", "v", "d"].contains(key) else { return false }
        if let r = e.window?.firstResponder, r is NSText { return false }
        return slideCommand(key, in: e.window)
    }

    /// A slide grid command, from a key or the Edit menu: "c" copy, "x" cut, "v" paste, "d" duplicate, "delete".
    /// False when the slide grid isn't what the operator is working in, so the command goes on to whatever is.
    func slideCommand(_ key: String, in window: NSWindow?) -> Bool {
        guard window?.title == AppIdentity.name || window?.identifier?.rawValue.hasPrefix("main") == true else { return false }
        let ui = UIState.shared
        guard !ui.editing, let pid = ui.presentationID, let p = Store.shared.presentation(pid) else { return false }
        // The selection only counts while it is still in the open presentation.
        let selected = ui.selectedSlideID.flatMap { SlideClipboard.locate($0, in: p) != nil ? $0 : nil }
        if key != "c", !ui.allows(.editSlides) { return true }   // swallowed, with the beep
        switch key {
        case "c":
            guard let id = selected else { return false }
            return SlideClipboard.copy([id], from: pid)
        case "x", "delete":
            // Edit > Undo puts it back, so Delete needs no question.
            guard let id = selected, let at = SlideClipboard.locate(id, in: p) else { return false }
            // In Show mode a click both selects a slide and puts it up, so this key would take away what the hall is
            // looking at. There the slide's own menu deletes it, and asks first. Anywhere, the slide that is live stays.
            if ui.showMode || Live.shared.slideID(of: pid) == id { NSSound.beep(); return true }
            if key == "x" { guard SlideClipboard.copy([id], from: pid) else { return false } }
            SlideClipboard.delete(id, in: pid)
            let slides = Store.shared.presentation(pid)?.groups[safe: at.group]?.slides ?? []
            ui.selectedSlideID = slides[safe: min(at.slide, slides.count - 1)]?.id
            return true
        case "v":
            let ids = SlideClipboard.paste(into: pid, after: selected)
            if let last = ids.last { ui.selectedSlideID = last }
            return !ids.isEmpty
        default:
            guard let id = selected, let copy = SlideClipboard.duplicate(id, in: pid) else { return false }
            ui.selectedSlideID = copy
            return true
        }
    }

    /// F1 to F6, handled before anything else in `handle`.
    static let clearKeys: [UInt16: Action] = [
        122: .clearAll,             // F1
        120: .clear(.slide),        // F2
        99: .clear(.media),         // F3
        118: .clear(.props),        // F4
        96: .clear(.messages),      // F5
        97: .clearToLogo,           // F6
    ]

    static let hotkeys = ["c": "Chorus", "v": "Verse", "b": "Bridge", "p": "Pre-Chorus", "t": "Tag", "e": "Ending", "i": "Intro"]
}

struct CueScreensCommands: Commands {
    @Environment(\.openWindow) private var openWindow
    var body: some Commands {
        // Command-W closes the window in front, but never the operator window: closing it left volunteers with
        // only black output windows. Window > CueScreens still brings it back if it goes.
        CommandGroup(replacing: .saveItem) {
            Button(L10n.t("Close Window")) {
                guard let w = NSApp.keyWindow else { return }
                if w.title == AppIdentity.name || w.identifier?.rawValue.hasPrefix("main") == true { NSSound.beep(); return }
                w.performClose(nil)
            }
            .keyboardShortcut("w")
            Divider()
            Button(L10n.t("Save")) { Store.shared.saveNow() }       // the library saves itself; this saves now
                .keyboardShortcut("s")
        }
        CommandGroup(replacing: .help) {
            Button(L10n.t("\(AppIdentity.name) Help")) { openWindow(id: "help") }
                .keyboardShortcut("?", modifiers: [.command])
        }
        CommandGroup(replacing: .appTermination) {
            Button(L10n.t("Relaunch \(AppIdentity.name)")) { ScreensEngineLink.relaunch() }
                .keyboardShortcut("q", modifiers: [.command, .option])
            Button(L10n.t("Quit \(AppIdentity.name)")) { NSApp.terminate(nil) }
                .keyboardShortcut("q")
        }
        CommandGroup(replacing: .newItem) {
            Button(L10n.t("New Playlist")) { NewItems.playlist() }
                .keyboardShortcut("n", modifiers: [.command, .option])
            NewFromTemplateMenu()
            Button(L10n.t("New Message")) { NewItems.presentation(.message) }
            Button(L10n.t("New Announcement")) { NewItems.presentation(.announcement) }
            Button(L10n.t("New Presentation")) { NewItems.presentation(.other) }
        }
        CommandGroup(after: .newItem) {
            Button(L10n.t("New Song from Lyrics...")) { if UIState.shared.allows(.editLibrary) { UIState.shared.showLyricPaste = true } }
                .keyboardShortcut("n", modifiers: [.command, .shift])
            Button(L10n.t("Import...")) { if UIState.shared.allows(.editLibrary) { UIState.shared.showImport = true } }
                .keyboardShortcut("i", modifiers: [.command])
            Button(L10n.t("Adjust Timing...")) { UIState.shared.showTiming = true }
                .keyboardShortcut("t", modifiers: [.command, .option])
                .disabled(UIState.shared.presentationID == nil)
            Button(L10n.t("Bible...")) { if UIState.shared.allows(.editLibrary) { UIState.shared.showBible = true } }
                .keyboardShortcut("b", modifiers: [.command, .shift])
        }
        CommandGroup(after: .sidebar) {
            ShowModeMenuItem()
            Button(L10n.t("Customize Show Mode...")) { UIState.shared.customizeShowMode() }
            Button(L10n.t("Looks, Themes and Stage...")) { DesignWindow.open() }
                .keyboardShortcut("l", modifiers: [.command, .shift])
            Button(UIState.shared.monitorsOff ? L10n.t("Show Program and Next") : L10n.t("Hide Program and Next")) { UIState.shared.monitorsOff.toggle() }
                .keyboardShortcut("p", modifiers: [.command, .option])
            Button(UIState.shared.playlistBinOpen ? L10n.t("Hide Playlists") : L10n.t("Show Playlists")) { UIState.shared.playlistBinOpen.toggle() }
                .keyboardShortcut("0", modifiers: [.command, .option])
            Button(UIState.shared.serviceOff ? L10n.t("Show Service") : L10n.t("Hide Service")) { UIState.shared.serviceOff.toggle() }
                .keyboardShortcut("1", modifiers: [.command, .option])
            Button(L10n.t("Media Browser")) { UIState.shared.toggleBrowser(.media) }
                .keyboardShortcut("2", modifiers: [.command, .option])
            Button(L10n.t("Audio Browser")) { UIState.shared.toggleBrowser(.audio) }
                .keyboardShortcut("3", modifiers: [.command, .option])
            Divider()
        }
        CommandMenu(L10n.t("Screens")) {
            Button(L10n.t("Show or Hide Screens")) {
                Live.shared.showScreens.toggle()
                OutputWindows.shared.sync()
            }
            .keyboardShortcut("1", modifiers: [.command])
            Button(L10n.t("Reopen Output Windows")) { OutputWindows.shared.coverOperator = true; OutputWindows.shared.sync(force: true) }
            Button(L10n.t("Identify Displays")) { OutputWindows.shared.identify() }
        }
        CommandMenu(L10n.t("Live")) {
            // The slide keys are the arrows, Space and Page Down; listed here so they can be found.
            Button(L10n.t("Next Slide (Right Arrow or Space)")) { Live.shared.perform(.next, source: "menu") }
            Button(L10n.t("Previous Slide (Left Arrow)")) { Live.shared.perform(.previous, source: "menu") }
            Divider()
            Button(L10n.t("Next Item")) { Live.shared.perform(.nextItem) }.keyboardShortcut(.downArrow, modifiers: [.command])
            Button(L10n.t("Previous Item")) { Live.shared.perform(.previousItem) }.keyboardShortcut(.upArrow, modifiers: [.command])
            Divider()
            Button(L10n.t("Clear All")) { Live.shared.perform(.clearAll) }
                .keyboardShortcut(.delete, modifiers: [.command, .shift])     // F1 too, from anywhere
            Button(L10n.t("Clear to Logo")) { Live.shared.perform(.clearToLogo) }
        }
    }
}

/// Starts the control servers. Kept apart so the control layer can grow
/// without touching the app shell.
@MainActor
enum AppLaunch {
    static func startServices() {
        // The engine test is a second copy of the app: no ports, no connector. So are the library
        // test and CUESCREENS_GUITEST, a copy to drive by hand beside the operator's own.
        let env = ProcessInfo.processInfo.environment
        guard env["CUESCREENS_ENGINETEST"] == nil, env["CUESCREENS_MACKEYSTEST"] == nil, env["CUESCREENS_BUILDSTEST"] == nil,
              env["CUESCREENS_LIBRARYTEST"] == nil, env["CUESCREENS_GUITEST"] == nil,
              env["CUESCREENS_BUNDLETEST"] == nil,
              env["CUESCREENS_FULLSCREENTEST"] == nil else { return }
        ControlServicesHook.start()
        MCPBridge.shared.start()
    }
}

/// View > Switch to Show Mode / Switch to Edit Mode, as in CueStack.
struct ShowModeMenuItem: View {
    var ui = UIState.shared
    var body: some View {
        // The four modes, Control-Command-1 to 4 (Command-1 is Show or Hide Screens). Command-M still flips Show and Edit.
        ForEach(UIState.Mode.visible) { m in
            Button(L10n.t(m.rawValue + "##mode")) { ui.mode = m }
                .keyboardShortcut(KeyEquivalent(Character(String(m.number))), modifiers: [.command, .control])
        }
        Button(ui.showMode ? L10n.t("Switch to Edit") : L10n.t("Switch to Show")) {
            Live.shared.perform(.showMode(!ui.showMode), source: "menu")
        }
        .keyboardShortcut("m")
    }
}

/// Help > CueScreens Help: the keys an operator uses and where to ask.
struct HelpView: View {
    private let keys: [(String, String)] = [
        (L10n.t("Right Arrow, Down Arrow, Space"), L10n.t("Next slide")),
        (L10n.t("Left Arrow, Up Arrow"), L10n.t("Previous slide")),
        (L10n.t("Command Down Arrow, Command Up Arrow"), L10n.t("Next or previous playlist item")),
        ("C, V, B, P, T, E, I", L10n.t("Chorus, Verse, Bridge, Pre-Chorus, Tag, Ending, Intro")),
        ("F1", L10n.t("Clear all")),
        (L10n.t("F2 to F5"), L10n.t("Clear slide, media, overlays, messages")),
        ("F6", L10n.t("Clear to logo (choose the logo in Settings, General)")),
        (L10n.t("Command 1"), L10n.t("Hide or show every output")),
        (L10n.t("Command Z, Shift Command Z"), L10n.t("Undo and redo: in a text box, the slide editor, or the library (a deleted song, a playlist change)")),
        (L10n.t("Command C, X, V, D"), L10n.t("Copy, cut, paste or duplicate the selected slide")),
        (L10n.t("Delete"), L10n.t("Delete the selected slide (Command Z brings it back)")),
        (L10n.t("Command F"), L10n.t("Search the library")),
        (L10n.t("Double click the top bar"), L10n.t("Zoom the window, as System Settings, Desktop and Dock says")),
        (L10n.t("Command M"), L10n.t("Switch between Show mode and Edit mode")),
        (L10n.t("Command Comma"), L10n.t("Settings")),
    ]
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(L10n.t("\(AppIdentity.name) Help")).font(Signal.sans(20, .bold))
            Text(L10n.t("Ask Claude to do it for you: add \(AppIdentity.name) to the Claude app (Settings, Connections, Add to Claude), then ask it to build a Sunday, fix a slide or change a look."))
                .font(Signal.sans(13)).fixedSize(horizontal: false, vertical: true)
            Text(L10n.t("Keys")).font(Signal.sans(13, .semibold)).foregroundStyle(Signal.inkMuted)
            Grid(alignment: .leading, horizontalSpacing: 18, verticalSpacing: 6) {
                ForEach(keys, id: \.0) { k in
                    GridRow {
                        Text(L10n.t(k.0)).font(Signal.mono(12))
                        Text(k.1).font(Signal.sans(12))
                    }
                }
            }
            Text(L10n.t("Closed an output window? Screens, Reopen Output Windows brings it back. Closed the operator window? Window, \(AppIdentity.name) brings it back."))
                .font(Signal.sans(12)).foregroundStyle(Signal.inkMuted).fixedSize(horizontal: false, vertical: true)
            Link(L10n.t("Built on \(AppIdentity.basis), an open project by Churchfront"), destination: URL(string: AppIdentity.basisURL)!)
                .font(Signal.sans(13, .semibold))
        }
        .padding(24)
        .frame(width: 560)
    }
}
