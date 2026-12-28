// Our addition (not in Churchfront Screens): pictures of every window and page, drawn in windows that are never put on a screen, to
// read the words in another language and see that they fit. Debug builds only.
#if DEBUG
import AppKit
import SwiftUI

/// CUESCREENS_SHOTSTEST=<folder> (with CUESCREENS_LANG=bg) on an empty test library; CUESCREENS_SHOTSONLY=a,b keeps those whose name starts so.
@MainActor
enum ShotsSelfTest {
    static func runIfAsked() {
        guard let dir = ProcessInfo.processInfo.environment["CUESCREENS_SHOTSTEST"] else { return }
        Task { @MainActor in await run(URL(fileURLWithPath: dir)); NSApp.terminate(nil) }
    }

    static func run(_ out: URL) async {
        func wait(_ s: Double) async { try? await Task.sleep(nanoseconds: UInt64(s * 1e9)) }
        try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        let only = ProcessInfo.processInfo.environment["CUESCREENS_SHOTSONLY"]?.split(separator: ",").map(String.init) ?? []
        await wait(0.8)
        func shot<V: View>(_ name: String, _ size: CGSize, settle: Double = 0.5, _ v: @autoclosure () -> V) async {
            guard only.isEmpty || only.contains(where: { name.hasPrefix($0) }) else { return }
            let host = NSHostingView(rootView: v().frame(width: size.width, height: size.height).background(Signal.bg).environment(\.colorScheme, .dark))
            host.frame = CGRect(origin: .zero, size: size)
            let w = NSWindow(contentRect: host.frame, styleMask: .borderless, backing: .buffered, defer: true)
            w.appearance = NSAppearance(named: .darkAqua); w.isReleasedWhenClosed = false; w.contentView = host
            host.layoutSubtreeIfNeeded(); await wait(settle); host.layoutSubtreeIfNeeded()
            if let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) {
                host.cacheDisplay(in: host.bounds, to: rep)
                try? rep.representation(using: .png, properties: [:])?.write(to: out.appendingPathComponent(name + ".png"))
            }
            w.contentView = nil
        }
        // The app icon, in the sizes iconutil makes AppIcon.icns from.
        if only.contains("икона") {
            let set = out.appendingPathComponent("AppIcon.iconset"); try? FileManager.default.createDirectory(at: set, withIntermediateDirectories: true)
            for pt in [16, 32, 128, 256, 512] { for x in [1, 2] {
                let r = ImageRenderer(content: AppIconArt(side: CGFloat(pt * x))); r.scale = 1
                if let c = r.cgImage { try? NSBitmapImageRep(cgImage: c).representation(using: .png, properties: [:])?.write(to: set.appendingPathComponent("icon_\(pt)x\(pt)\(x == 2 ? "@2x" : "").png")) }
            } }
            return
        }
        let store = Store.shared, live = Live.shared, ui = UIState.shared
        // A song that is up, with a chorus and a shape that comes in on its own.
        // CUESCREENS_SHOTSPLAYLIST=<name>: a real playlist as it is, its first item up, for a picture of a church's own library.
        let named = ProcessInfo.processInfo.environment["CUESCREENS_SHOTSPLAYLIST"]
        guard let pl = named.flatMap({ n in store.show.playlists.first { $0.name.trimmingCharacters(in: .whitespaces) == n } }) ?? store.show.playlists.first else { return }
        let first = pl.items.lazy.compactMap { i -> Presentation? in if case .presentation(let id) = i.kind { return store.presentation(id) } else { return nil } }.first
        guard var song = named == nil ? store.presentations.first(where: { $0.kind == .song }) : first else { return }
        var star = SlideElement(kind: .shape, box: Box(x: 1300, y: 620, w: 360, h: 320)); star.shape = .star; star.fill = RGBA(r: 1, g: 0.8, b: 0.3, a: 0.4)
        star.backdropBlur = 30; star.arrival = Arrival(effect: .zoom, press: 1)
        if named == nil { song.groups[0].slides[0].elements.append(star); store.update(song) }
        ui.playlistID = pl.id; ui.presentationID = song.id
        live.trigger(Live.Cue(presentationID: song.id, index: named == nil ? 0 : min(1, song.ordered().count - 1))); await wait(named == nil ? 0.4 : 4)

        let big = CGSize(width: 1500, height: 900)
        for m in UIState.Mode.allCases { ui.mode = m; await shot("главен-\(m)", big, settle: 0.9, MainView()) }
        for m in UIState.Mode.allCases { ui.mode = m; await shot("тесен-\(m)", CGSize(width: 1180, height: 720), settle: 0.7, MainView()) }
        if let m = UIState.Mode.allCases.first(where: { "\($0)" == "program" }) {
            ui.mode = m
            for t in UIState.Tool.allCases { ui.inspector = .tools; ui.tool = t; await shot("инструмент-\(t)", big, settle: 0.6, MainView()) }
            for s in UIState.SidebarMode.allCases { ui.inspector = .slide; ui.sidebar = s; await shot("страна-\(s)", big, settle: 0.6, MainView()) }
            ui.sidebar = .playlists
        }
        for p in SettingsView.Page.allCases { UserDefaults.standard.set(p.rawValue, forKey: "settingsPage"); await shot("настройки-\(p)", CGSize(width: 1220, height: 1100), settle: 0.6, SettingsView()) }
        for p in ["video"] { UserDefaults.standard.set(p, forKey: "settingsPage") }
        await shot("помощ", CGSize(width: 760, height: 900), HelpView())
        await shot("изгледи-теми", CGSize(width: 1320, height: 860), DesignView())
        await shot("екрани", CGSize(width: 1000, height: 1000), ScreenSetupView())
        await shot("библия", CGSize(width: 620, height: 640), BibleSheet())
        await shot("избор-медия", CGSize(width: 480, height: 560), settle: 2, MediaChooserView(kinds: MediaChooser.seen) { _ in })
        await shot("внос", CGSize(width: 560, height: 600), ImportSheet())
        await shot("текст-песен", CGSize(width: 700, height: 640), LyricPasteSheet())
        var pic = MediaRef(path: "/System/Library/Desktop Pictures/Solid Colors/Teal.png", kind: .image); pic.adjust = MediaAdjust(); pic.adjust?.effects = [MediaEffect(.warmth), MediaEffect(.tint), MediaEffect(.vignette)]
        await shot("медия", CGSize(width: 900, height: 900), MediaEditorSheet(media: .constant(pic)))
        for full in [false, true] {
            UserDefaults.standard.set(full, forKey: "editorFull")
            await shot(full ? "редактор-пълен" : "редактор", CGSize(width: 1400, height: 900), settle: 0.8, EditorView(presentationID: song.id))
        }
        UserDefaults.standard.removeObject(forKey: "editorFull")
        var rule = star; rule.showWhen = ShowWhen(); rule.showWhen?.what = .clock
        await shot("обект-форма", CGSize(width: 460, height: 1300), ObjectInspector(element: .constant(rule), theme: store.defaultTheme, onDelete: {}, onEditMedia: {}, previewBuild: {}))
        var words = SlideElement(text: "Пеем на Бога с радост днес", box: Box(x: 200, y: 200, w: 1500, h: 400)); words.style = TextStyle()
        await shot("обект-текст", CGSize(width: 860, height: 1500), ObjectInspector(element: .constant(words), theme: store.defaultTheme, onDelete: {}, onEditMedia: {}, previewBuild: {}))
        // The points of a shape on the canvas.
        var curved = star; curved.box = Box(x: 500, y: 200, w: 900, h: 700)
        PathEditing.shared.begin(&curved); PathEditing.shared.node = 2; curved.path?.toggleCurve(2)
        await shot("точки", CGSize(width: 960, height: 540), ZStack(alignment: .topLeading) {
            SlideCanvas(slide: { var s = Slide(); s.elements = [curved]; return s }(), theme: store.defaultTheme, live: false).scaleEffect(0.5, anchor: .topLeading).frame(width: 960, height: 540, alignment: .topLeading)
            PathPoints(element: .constant(curved), scale: 0.5).coordinateSpace(name: "slideCanvas")
        })
        PathEditing.shared.end()
        live.perform(.clearAll)
    }
}
#endif
