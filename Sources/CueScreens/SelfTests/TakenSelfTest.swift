// Our addition (not in Churchfront Screens): checks of the repairs taken from other churches' copies. Debug builds only.
#if DEBUG
import AppKit
import AVFoundation
import CoreImage
import SwiftUI

/// CUESCREENS_TAKENTEST=<out.json> on an empty test library: one true or false per check.
@MainActor
enum TakenSelfTest {
    static var results: [String: Any] = [:]
    static func check(_ name: String, _ ok: Bool, _ note: Any? = nil) { results[name] = ok; if !ok, let note { results[name + " ?"] = "\(note)" } }
    static func wait(_ s: Double) async { try? await Task.sleep(nanoseconds: UInt64(s * 1e9)) }

    static func runIfAsked() {
        guard let out = ProcessInfo.processInfo.environment["CUESCREENS_TAKENTEST"] else { return }
        Task { @MainActor in
            await wait(1)
            awake(); lists(); lowerThird(); trails(); search(); reach(); backups(); damaged(); await keys(); await quitting(); music(); await recording()
            try? JSONSerialization.data(withJSONObject: results, options: [.prettyPrinted, .sortedKeys]).write(to: URL(fileURLWithPath: out))
            NSApp.terminate(nil)
        }
    }

    static func temp(_ name: String) -> URL {
        let u = FileManager.default.temporaryDirectory.appendingPathComponent("taken-\(name)-\(UUID().uuidString)")
        try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
        return u
    }

    /// The displays stay awake while something needs them, and only then.
    static func awake() {
        func needed(_ o: [OutputTarget], showing: Bool = false, playing: Bool = false, sending: Bool = false) -> Bool {
            StayAwake.needed(outputs: o, showing: showing, playing: playing, sending: sending)
        }
        check("awake.nothing", !needed([]) && !needed([.none]) && !needed([.window]))
        check("awake.display", needed([.none, .display("Wall")]) && needed([.ndi(name: "A", alpha: false)]) && needed([.syphon(name: "B", alpha: true)]))
        check("awake.windowOnlyWhileShowing", needed([.window], showing: true))
        check("awake.soundAndStream", needed([], playing: true) && needed([], sending: true))
        StayAwake.shared.start()
        check("awake.notInTestCopies", !StayAwake.shared.isHeld)
    }

    /// A control drawn before its item was deleted still has its binding: reading and writing it must not end the app.
    static func lists() {
        var list = [MediaEffect(.glow), MediaEffect(.tint)]
        let b = Binding(get: { list }, set: { list = $0 })
        let second = b.byID(list[1]), was = list[1]
        list.remove(at: 1)
        check("lists.goneReadsAsItWas", second.wrappedValue == was)
        second.wrappedValue.amount = 0.9
        check("lists.goneChangesNothing", list.count == 1 && list[0].amount == MediaEffect(.glow).amount)
        let first = b.byID(list[0])
        list.insert(MediaEffect(.tint), at: 0)
        first.wrappedValue.amount = 0.3
        check("lists.movedFollowsItsItem", list[1].amount == 0.3 && list[0].amount != 0.3)
    }

    static func lowerThird() {
        var l = LowerThird(name: "Plain")
        l.accent = nil; l.textBuild = nil; l.barGradient = RGBA(r: 1, g: 0, b: 0); l.bottom = 33
        let back = (try? JSONEncoder().encode(l)).flatMap { try? JSONDecoder().decode(LowerThird.self, from: $0) }
        check("lowerThird.noneStaysNone", back?.accent == nil && back?.textBuild == nil && back != nil)
        check("lowerThird.restIsKept", back == l)
        let full = LowerThird(name: "Full")
        check("lowerThird.startingOne", (try? JSONEncoder().encode(full)).flatMap { try? JSONDecoder().decode(LowerThird.self, from: $0) } == full)
    }

    /// A picture smaller than the frame leaves clear, written pixels around it, not whatever the buffer held.
    static func trails() {
        var a = MediaAdjust(); a.zoom = 0.5
        let size = CGSize(width: 64, height: 36)
        let red = CIImage(color: CIColor(red: 1, green: 0, blue: 0)).cropped(to: CGRect(origin: .zero, size: size))
        let out = MediaFilter.videoFrame(red, a, into: size)
        check("trails.wholeFrame", out.extent == CGRect(origin: .zero, size: size), out.extent)
        var px = [UInt8](repeating: 200, count: 4)
        CIContext().render(out, toBitmap: &px, rowBytes: 4, bounds: CGRect(x: 1, y: 1, width: 1, height: 1), format: .RGBA8, colorSpace: CGColorSpace(name: CGColorSpace.sRGB))
        check("trails.cornerIsClear", px == [0, 0, 0, 0], px)
    }

    static func search() {
        func song(_ name: String, _ words: String) -> Presentation { var p = Presentation(name: name); p.groups = [SlideGroup(name: "Verse", color: SlideGroup.defaultColor(for: "Verse"), slides: [.text(words)])]; return p }
        let all = [song("Amazing", "Way maker, miracle worker"), song("My Waymaker", "la"), song("Waymaker", "la"), song("Благодат", "Голяма благодат")]
        check("search.nameFirst", LibrarySearch.hits(all, "way maker").map(\.presentation.name) == ["Waymaker", "My Waymaker", "Amazing"], LibrarySearch.hits(all, "way maker").map(\.presentation.name))
        check("search.bulgarian", LibrarySearch.hits(all, "БЛАГОДАТ").first?.presentation.name == "Благодат")
        check("search.nothing", LibrarySearch.hits(all, "zzz").isEmpty && LibrarySearch.hits(all, " ").count == 4)
    }

    static func reach() {
        var s = ScreenConfig(name: "Wall"); s.enabled = true; s.output = .display("1|Wall")
        check("reach.working", ScreenReach.of(s, outputsOn: true, connected: { _ in true }) == .working)
        check("reach.missing", ScreenReach.of(s, outputsOn: true, connected: { _ in false }) == .missing("Wall"))
        check("reach.off", ScreenReach.of(s, outputsOn: false, connected: { _ in true }) == .off)
        var other = s; other.id = UUID()
        check("reach.unseen", ScreenReach.unseen([s], outputsOn: true, connected: { _ in false }) && ScreenReach.unseen([s], outputsOn: false, connected: { _ in true }))
        check("reach.oneIsEnough", !ScreenReach.unseen([s, other], outputsOn: true, connected: { _ in true }) && !ScreenReach.unseen([], outputsOn: false))
    }

    static func backups() {
        func e(_ i: Int, _ note: String) -> Backups.Entry { .init(folder: URL(fileURLWithPath: "/x/\(note)\(i)"), date: Date(timeIntervalSince1970: Double(-i)), presentations: 0, note: note) }
        let daily = (0..<33).map { e($0, "daily") }, asked = (0..<31).map { e($0, "before") }
        let old = Backups.tooOld(asked + daily)
        check("backups.countedApart", old.count == 4 && old.filter { $0.note == "daily" }.count == 3, old.map(\.id))
        check("backups.fewStay", Backups.tooOld(Array(daily.prefix(20)) + Array(asked.prefix(20))).isEmpty)
        // A backup whose folder has gone is an error, never an empty library.
        let before = Store.shared.presentations.count
        var failed = false
        do { try Backups.shared.restore(e(1, "gone")) } catch { failed = true }
        check("backups.goneIsAnError", failed && Store.shared.presentations.count == before)
        // The same when only its presentations have gone.
        let half = temp("half a backup"); defer { try? FileManager.default.removeItem(at: half) }
        let enc = JSONEncoder(); enc.dateEncodingStrategy = .iso8601
        try? enc.encode(Store.shared.show).write(to: half.appendingPathComponent("show.json"))
        var said = "nothing"
        do { try Backups.shared.restore(.init(folder: half, date: Date(), presentations: 5, note: "half")) } catch { said = "\((error as NSError).code)" }
        check("backups.halfIsAnError", said == "\(CocoaError.fileReadNoSuchFile.rawValue)" && Store.shared.presentations.count == before, said)
    }

    /// A damaged file is reported and left as it is; the rest loads.
    static func damaged() {
        let fm = FileManager.default, root = temp("damaged"), dir = root.appendingPathComponent("Presentations")
        defer { try? fm.removeItem(at: root) }
        let s = Store(root: root)
        var p = Presentation(name: "Good"); p.groups = [SlideGroup(name: "Verse", color: SlideGroup.defaultColor(for: "Verse"), slides: [.text("words")])]
        s.update(p); s.saveNow()
        let bad = dir.appendingPathComponent("Damaged.json"), junk = Data("{ not a presentation".utf8)
        try? junk.write(to: bad)
        try? junk.write(to: root.appendingPathComponent("show.json"))
        let t = Store(root: root)
        check("damaged.restLoads", t.presentations.contains { $0.name == "Good" })
        check("damaged.said", t.unreadFiles == ["Damaged.json"] && t.problems.contains { $0.contains("Damaged.json") } && t.problems.contains { $0.contains("show.json") }, t.problems)
        t.update(Presentation(name: "Damaged")); t.saveNow()
        check("damaged.neverSavedOver", (try? Data(contentsOf: bad)) == junk)
        let kept = ((try? fm.contentsOfDirectory(atPath: root.path)) ?? []).filter { $0.hasPrefix("show") && $0 != "show.json" }
        check("damaged.showIsKept", kept.contains { (try? Data(contentsOf: root.appendingPathComponent($0))) == junk }, kept)
    }

    /// Delete on the keyboard in Show mode, and the number keys only while the macros can be seen.
    static func keys() async {
        let ui = UIState.shared, store = Store.shared
        var p = Presentation(name: "Keys"); p.groups = [SlideGroup(name: "Verse", color: SlideGroup.defaultColor(for: "Verse"), slides: [.text("one"), .text("two"), .text("three")])]
        store.update(p)
        guard let window = NSApp.windows.first(where: { $0.title == AppIdentity.name || $0.identifier?.rawValue.hasPrefix("main") == true }) else { check("keys.window", false); return }
        let wasShow = ui.showMode
        func count() -> Int { store.presentation(p.id)?.groups[0].slides.count ?? -1 }
        ui.presentationID = p.id; ui.selectedSlideID = p.groups[0].slides[1].id
        ui.showMode = true
        check("keys.showModeKeepsTheSlide", KeyControl.shared.slideCommand("delete", in: window) && KeyControl.shared.slideCommand("x", in: window) && count() == 3, count())
        ui.showMode = false
        Live.shared.perform(.triggerSlide(presentation: p.id, index: 1))
        await wait(0.3)
        check("keys.liveSlideStays", Live.shared.slideID(of: p.id) == p.groups[0].slides[1].id && KeyControl.shared.slideCommand("delete", in: window) && count() == 3, Live.shared.slide as Any)
        ui.selectedSlideID = p.groups[0].slides[2].id
        check("keys.otherSlideGoes", KeyControl.shared.slideCommand("delete", in: window) && count() == 2, count())
        Live.shared.perform(.clearAll)

        for _ in 0..<20 where OperatorPanel.showing { await wait(0.1) }
        let before = OperatorPanel.showing
        let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 420, height: 300), styleMask: [.titled], backing: .buffered, defer: false)
        w.isReleasedWhenClosed = false; w.alphaValue = 0
        w.contentView = NSHostingView(rootView: OperatorPanel())
        w.orderBack(nil); await wait(0.6)
        let during = OperatorPanel.showing
        w.contentView = nil; w.close(); await wait(0.6)
        check("keys.macrosOnlyWhileSeen", !before && during && !OperatorPanel.showing, "\(before) \(during) \(OperatorPanel.showing)")
        ui.showMode = wasShow
    }

    static func quitting() async {
        guard let main = NSApp.windows.first(where: { $0.identifier?.rawValue.hasPrefix("main") == true }) else { check("quitting.window", false); return }
        check("quitting.redButtonAsks", main.standardWindowButton(.closeButton)?.target is CloseAnswer)
        let sheet = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 200, height: 100), styleMask: [.titled], backing: .buffered, defer: false)
        sheet.isReleasedWhenClosed = false; sheet.alphaValue = 0
        main.beginSheet(sheet) { _ in }
        await wait(0.4)
        check("quitting.panelDoesNotHold", Quitting.panelOpen && !sheet.preventsApplicationTerminationWhenModal)
        main.endSheet(sheet); await wait(0.2)
        check("quitting.panelGone", !Quitting.panelOpen)
    }

    /// A looping playlist whose files are all gone stops, instead of going round until the app ends.
    static func music() {
        let store = Store.shared
        for shuffle in [false, true] {
            var pl = AudioPlaylist(name: "Gone", tracks: (1...3).map { MediaRef(path: "/nowhere/\($0).mp3", kind: .audio) })
            pl.loop = true; pl.shuffle = shuffle
            store.editShow { $0.audioPlaylists.append(pl) }
            AudioDeck.shared.play(playlist: pl.id)
            check("music.goneStops.\(shuffle ? "shuffled" : "inOrder")", AudioDeck.shared.playing == nil)
        }
    }

    /// A recording is whole when the app quits in the middle of it; the same file then plays, holds its last picture,
    /// and starts over when it is pressed again.
    static func recording() async {
        let b = Broadcast.shared
        guard !b.recording, !b.streaming else { check("recording.idle", false); return }
        b.audioDeviceID = nil
        do { try b.startRecording() } catch { check("recording.starts", false, error); return }
        guard let url = b.recordingURL else { check("recording.starts", false); return }
        defer { try? FileManager.default.removeItem(at: url) }
        await wait(1.6)
        b.finishForQuit()
        let seconds = (try? await AVURLAsset(url: url).load(.duration).seconds) ?? 0
        check("recording.wholeAtQuit", !b.recording && seconds > 0.8, seconds)

        var m = MediaRef(path: url.path, kind: .video); m.loop = false      // so it holds its last picture
        let live = Live.shared, deck = MediaDeck.shared
        live.perform(.playMedia(m))
        for _ in 0..<60 where !deck.heldAtEnd { await wait(0.1) }
        check("held.restsAtItsEnd", deck.heldAtEnd && live.media != nil)
        live.perform(.playMedia(m))
        await wait(0.5)
        check("held.pressedAgainPlays", !deck.heldAtEnd && deck.current.player.rate > 0, deck.current.player.rate)
        // The fader moved while a sound fades in ends at the fader, not at nothing.
        deck.gain = 0.4; await wait(0.3)
        check("held.gainKeeps", abs(deck.current.player.volume - 0.4) < 0.01, deck.current.player.volume)
        deck.gain = 1
        live.perform(.clearAll)
        await wait(0.5)
    }
}
#endif
