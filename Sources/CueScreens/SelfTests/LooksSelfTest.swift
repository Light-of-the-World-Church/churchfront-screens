// Our addition (not in Churchfront Screens): checks the looks added for the church's ProPresenter slides (gradients on some
// words, cut out letters, timer rules, templates, line metrics, picture colors) and draws the editor's own panels to files.
// Runs from HallScreensSelfTest with {"out": folder, "checks": true} on a test library; never opens a window on a screen.
#if DEBUG
import AppKit
import CoreImage
import SwiftUI

@MainActor
enum LooksSelfTest {
    private static var results: [[String: Any]] = []
    private static func check(_ name: String, _ ok: Bool, _ got: Any = "") {
        results.append(["name": name, "ok": ok, "got": "\(got)"])
    }

    /// The picture's own sRGB bytes. (`colorAt` reads this kind of picture through another space: pure red comes out with green in it.)
    private static func plain(_ c: CGImage) -> NSBitmapImageRep? {
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: c.width, pixelsHigh: c.height, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                         colorSpaceName: .deviceRGB, bytesPerRow: c.width * 4, bitsPerPixel: 32), let data = rep.bitmapData,
              let ctx = CGContext(data: data, width: c.width, height: c.height, bitsPerComponent: 8, bytesPerRow: c.width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ctx.draw(c, in: CGRect(x: 0, y: 0, width: c.width, height: c.height))
        return rep
    }
    private static func pixel(_ b: NSBitmapImageRep, _ x: Int, _ y: Int) -> [Double] {
        guard let d = b.bitmapData, x >= 0, y >= 0, x < b.pixelsWide, y < b.pixelsHigh else { return [] }
        let p = d + y * b.bytesPerRow + x * 4
        return [Double(p[0]) / 255, Double(p[1]) / 255, Double(p[2]) / 255]
    }

    /// A slide drawn over `under` at a quarter of its size, as pixels.
    private static func draw(_ s: Slide, under: Color = .black, live: Bool = false) -> NSBitmapImageRep? {
        let d = s.designSize
        let v = SlideCanvas(slide: s, theme: Theme(name: "Празна"), drawThemeBackground: false, live: live).environment(\.wordsCanvas, d)
            .frame(width: d.width, height: d.height).background(under)
        let r = ImageRenderer(content: v); r.scale = 0.25
        return r.cgImage.flatMap(plain)
    }
    /// How much of a part of the picture passes `f` (r, g, b 0 to 1), and the mean x of those pixels (0 to 1 of the width).
    private static func share(_ b: NSBitmapImageRep?, x: ClosedRange<Double> = 0...1, y: ClosedRange<Double> = 0...1, _ f: (Double, Double, Double) -> Bool) -> Double {
        guard let b else { return -1 }
        var hit = 0, all = 0
        for py in stride(from: Int(y.lowerBound * Double(b.pixelsHigh - 1)), through: Int(y.upperBound * Double(b.pixelsHigh - 1)), by: 2) {
            for px in stride(from: Int(x.lowerBound * Double(b.pixelsWide - 1)), through: Int(x.upperBound * Double(b.pixelsWide - 1)), by: 2) {
                let c = pixel(b, px, py); guard c.count == 3 else { continue }
                all += 1
                if f(c[0], c[1], c[2]) { hit += 1 }
            }
        }
        return all == 0 ? -1 : Double(hit) / Double(all)
    }

    static func run(out: URL) async {
        try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        let store = Store.shared
        let red = RGBA(r: 1, g: 0, b: 0), blue = RGBA(r: 0, g: 0, b: 1), green = RGBA(r: 0, g: 1, b: 0)

        // 1. Every new field survives a save and a load; a library without them loads with the old look.
        var full = SlideElement(text: "Слава на Бога", box: Box(x: 100, y: 100, w: 1700, h: 400))
        var st = TextStyle(); st.exact = true; st.face = "AvenirNext-Bold"; st.font = "Avenir Next"; st.lineHeight = 0.9; st.paragraphSpacing = 12; st.justified = true; st.smallCaps = true; st.margin = 5
        st.gradient = TextGradient([red, green, blue], angle: 30); st.lineBox = { var l = LineBox(); l.fit = .widest; l.taller = 9; l.down = -4; l.fade = TextGradient([red, blue], radial: true); return l }()
        full.style = st; full.shape = .star; full.sides = 7; full.depth = 0.3; full.strokeDash = .dotted; full.fill = red; full.fillFade = TextGradient([red, blue]); full.cutsOut = true
        full.path = ShapePath(nodes: [.init(x: 0, y: 0), .init(x: 1, y: 0.2, inX: 0.9, inY: 0.1, outX: 1, outY: 0.4), .init(x: 0.5, y: 1)])
        full.showWhen = ShowWhen(timerID: UUID(), timer: "UK Lang", state: .left)
        full.spans = [TextSpan(text: "Слава", look: { var l = RunLook(); l.gradient = TextGradient([red, blue]); l.weight = 900; l.face = "x"; l.tracking = 3; l.raise = 0.3; l.align = .trailing; l.upper = true; return l }()), TextSpan(text: " на Бога", look: RunLook())]
        let enc = JSONEncoder(), dec = JSONDecoder()
        let back = try? dec.decode(SlideElement.self, from: enc.encode(full))
        check("пълен запис и четене", back == full)
        let t = SlideTemplate(name: "Проба", folder: "Наши", slide: { var s = Slide(); s.elements = [full]; return s }())
        check("шаблон: запис и четене", (try? dec.decode(SlideTemplate.self, from: enc.encode(t))) == t)
        let old = try? dec.decode(SlideElement.self, from: Data(#"{"kind":"text","text":"Hi","shape":"ellipse"}"#.utf8))
        check("стар запис се чете", old?.shape == .ellipse && old?.showWhen == nil && old?.path == nil && old?.strokeDash == .solid && TextStyle().needsExact == false)
        check("стар стил рисува по стария начин", (try? dec.decode(TextStyle.self, from: Data("{}".utf8)))?.needsExact == false)

        // 2. A gradient on one word only.
        var two = SlideElement(text: "ИСУС\nСЕ РОДИ", box: Box(x: 0, y: 200, w: 1920, h: 680))
        var plain = TextStyle(); plain.font = "Helvetica Neue"; plain.weight = 900; plain.size = 220; plain.shadow = false; plain.color = .white
        two.style = plain
        two.spans = [TextSpan(text: "ИСУС\n", look: { var l = RunLook(); l.gradient = TextGradient([red, blue], angle: 0); return l }()), TextSpan(text: "СЕ РОДИ", look: RunLook())]
        var s2 = Slide(); s2.elements = [two]
        let p2 = draw(s2)
        let leftRed = share(p2, x: 0.2...0.5, y: 0.2...0.5) { r, g, b in r > 0.5 && b < 0.5 && g < 0.2 }, rightBlue = share(p2, x: 0.5...0.8, y: 0.2...0.5) { r, g, b in b > 0.5 && r < 0.5 && g < 0.2 }
        let white = share(p2, x: 0.1...0.9, y: 0.5...0.8) { r, g, b in r > 0.9 && g > 0.9 && b > 0.9 }
        check("преливка само на една дума", leftRed > 0.05 && rightBlue > 0.05 && white > 0.05, [leftRed, rightBlue, white])
        check("другите думи без преливка", share(p2, y: 0.52...0.8) { r, g, _ in abs(r - g) > 0.2 } < 0.001)

        // 3. Letters cut out of their box: the green behind shows through, the box is red around them.
        var cut = SlideElement(text: "ББ", box: Box(x: 400, y: 300, w: 1120, h: 480), style: plain)
        cut.style?.size = 380; cut.fill = red; cut.cutsOut = true
        var s3 = Slide(); s3.elements = [cut]
        let p3 = draw(s3, under: .green)
        let hole = share(p3, x: 0.3...0.7, y: 0.35...0.65) { r, g, _ in g > 0.8 && r < 0.2 }, box3 = share(p3, x: 0.22...0.78, y: 0.3...0.7) { r, g, _ in r > 0.8 && g < 0.2 }
        check("изрязани букви", hole > 0.1 && box3 > 0.2, [hole, box3])
        var notCut = s3; notCut.elements[0].cutsOut = false
        check("без изрязване няма дупки", share(draw(notCut, under: .green), x: 0.3...0.7, y: 0.35...0.65) { r, g, _ in g > 0.8 && r < 0.2 } < 0.001)

        // 4. Shapes: each draws, and differently from a rectangle; the torn strip's edges aren't straight; a fill gradient.
        var areas: [String: Double] = [:]
        for k in ShapeKind.offered where k != .line {
            var e = SlideElement(kind: .shape, box: Box(x: 460, y: 240, w: 1000, h: 600)); e.shape = k; e.fill = .white
            var s = Slide(); s.elements = [e]
            areas[k.rawValue] = (share(draw(s), x: 0.245...0.755, y: 0.232...0.768) { r, _, _ in r > 0.5 } * 1000).rounded() / 1000
        }
        check("форми", (areas["rectangle"] ?? 0) > 0.99 && areas.allSatisfy { $0.key == "rectangle" || ($0.value > 0.15 && $0.value < 0.99) }, areas)
        var f = SlideElement(kind: .shape, box: Box(x: 0, y: 0, w: 1920, h: 1080)); f.fill = red; f.fillFade = TextGradient([red, blue], angle: 0)
        var s4 = Slide(); s4.elements = [f]
        let p4 = draw(s4)
        var c4: [[Double]] = []
        for x in [0.02, 0.25, 0.5, 0.75, 0.98] {
            if let p4 { c4.append(pixel(p4, Int(x * Double(p4.pixelsWide - 1)), 100)) }
        }
        let want4: [Double] = [0.98, 0.75, 0.5, 0.25, 0.02]
        var good4 = c4.count == 5
        for (c, w) in zip(c4, want4) where abs(c[0] - w) > 0.03 || c[1] > 0.03 || abs(c[2] - (1 - w)) > 0.03 { good4 = false }
        check("преливка във форма", good4, c4)

        // 5. An object that follows a timer: only while it runs, and only on the screens (the canvas always shows it).
        let timer = TimerDef(name: "UK Lang")
        store.editShow { $0.timers.append(timer) }
        var rule = SlideElement(kind: .shape, box: Box(x: 0, y: 0, w: 1920, h: 1080)); rule.fill = .white; rule.showWhen = ShowWhen(timerID: timer.id, timer: "UK Lang", state: .running)
        var s5 = Slide(); s5.elements = [rule]
        func lit(_ s: Slide, live: Bool) -> Bool { share(draw(s, live: live)) { r, _, _ in r > 0.9 } > 0.9 }
        let stopped = lit(s5, live: true), editor = lit(s5, live: false)
        Live.shared.timers[timer.id] = { var r = Live.TimerRun(); r.running = true; return r }()
        let running = lit(s5, live: true)
        var s5b = s5; s5b.elements[0].showWhen?.state = .stopped
        let other = lit(s5b, live: true)
        var s5c = s5; s5c.elements[0].showWhen = ShowWhen(timerID: UUID(), timer: "uk lang", state: .running)   // brought in with another id
        let byName = lit(s5c, live: true)
        Live.shared.timers[timer.id] = nil
        check("показва се само докато таймерът върви", !stopped && editor && running && !other && byName, [stopped, editor, running, other, byName])

        // 6. Templates: the words stay and go to the right boxes; nothing is lost.
        func box(_ name: String, _ text: String, y: Double) -> SlideElement { var e = SlideElement(text: text, box: Box(x: 0, y: y, w: 1920, h: 200), style: plain); e.name = name; return e }
        var tpl = Slide(); tpl.elements = [box("UK text", "ENGLISH", y: 700), box("BG text", "БЪЛГАРСКИ", y: 100), box("Час", "{time}", y: 950)]
        tpl.elements[1].style?.color = red; tpl.background = blue; tpl.design = DesignSize(w: 3600, h: 1080)
        let T = SlideTemplate(name: "Т", slide: tpl)
        var mine = Slide(); mine.elements = [box("BG text", "Тиха нощ", y: 5), box("", "Silent night", y: 6), box("", "Трето", y: 7)]; mine.notes = "бележка"
        let done = T.applied(to: mine)
        let by = Dictionary(done.elements.map { ($0.text, $0) }, uniquingKeysWith: { a, _ in a })
        check("шаблон: думите по местата си", by["Тиха нощ"]?.box.y == 100 && by["Тиха нощ"]?.style?.color == red && by["Silent night"]?.box.y == 700 && by["{time}"]?.box.y == 950, done.elements.map { "\($0.text)@\($0.box.y)" })
        check("шаблон: излишните думи остават", by["Трето"]?.box.y == 7 && done.notes == "бележка" && done.background == blue && done.design?.w == 3600)
        check("шаблон: думите на шаблона не влизат", by["ENGLISH"] == nil && by["БЪЛГАРСКИ"] == nil)
        var one = Slide(); one.elements = [box("", "Само това", y: 1)]
        check("шаблон: празните места изчезват", T.applied(to: one).elements.filter { $0.kind == .text }.count == 2)
        check("шаблон: излишните думи пазят мястото си на широк слайд", by["Трето"]?.box.x == 0 && by["Трето"]?.box.w == 3600, by["Трето"]?.box.w ?? -1)
        var uneven = Slide(); uneven.elements = [box("", "", y: 0), box("", "", y: 300)]; uneven.elements[0].style?.size = 60; uneven.elements[1].style?.size = 170
        var single = Slide(); single.elements = [box("", "Само на български", y: 9)]
        let sat = SlideTemplate(name: "2", slide: uneven).applied(to: single).elements
        check("шаблон: малко думи отиват в едрата кутия", sat.count == 1 && sat[0].box.y == 300 && sat[0].style?.size == 170, sat.map(\.box.y))
        let fresh = T.applied(to: Slide())
        check("шаблон на празен слайд: кутиите чакат думи", fresh.elements.filter { $0.kind == .text && $0.text.isEmpty }.count == 2 && fresh.elements.contains { $0.text == "{time}" } && fresh.elements.contains { $0.style?.color == red })
        check("шаблон: два пъти дава същото", { let a = T.applied(to: mine), b = T.applied(to: a); return a.elements.map(\.text).sorted() == b.elements.map(\.text).sorted() && a.elements.map(\.box.y).sorted() == b.elements.map(\.box.y).sorted() }())
        var p = Presentation(name: "Песен", groups: [SlideGroup(name: "1", color: red, slides: [mine, Slide(), one])])
        p.apply(T)
        check("шаблон на цялата песен", p.groups[0].slides[0].background == blue && p.groups[0].slides[1].elements.isEmpty && p.groups[0].slides[1].background == nil && p.groups[0].slides[2].background == blue)

        // 7. Brightness as ProPresenter does it: half grey less 0.224 is 0.276, not black.
        var a = MediaAdjust(); a.brightness = -0.224; a.asSeen = true
        let grey = CIImage(color: CIColor(red: 0.5, green: 0.5, blue: 0.5, colorSpace: CGColorSpace(name: CGColorSpace.sRGB)!)!).cropped(to: CGRect(x: 0, y: 0, width: 32, height: 32))
        func tone(_ a: MediaAdjust) -> Double {
            let o = MediaFilter.apply(grey, a, into: CGSize(width: 32, height: 32))
            guard let cg = MediaFilter.context.createCGImage(o, from: CGRect(x: 0, y: 0, width: 32, height: 32), format: .RGBA8, colorSpace: CGColorSpace(name: CGColorSpace.sRGB)!) else { return -1 }
            return Double(NSBitmapImageRep(cgImage: cg).colorAt(x: 16, y: 16)?.redComponent ?? -1)
        }
        check("яркост като в ProPresenter", abs(tone(a) - 0.276) < 0.012, tone(a))
        check("без настройка сивото не се мени", abs(tone(MediaAdjust()) - 0.5) < 0.006, tone(MediaAdjust()))

        // 8. ProPresenter's themes come in as templates and draw.
        let themes = ProPresenterThemes.read(workspace: ProPresenterPlaylists.activeWorkspace)
        let bare = themes.filter { $0.slide.elements.isEmpty && $0.slide.background == nil }.map { "\($0.folder): \($0.name)" }
        check("всяка тема носи нещо", bare.isEmpty, bare)
        let dark = themes.filter { t in t.slide.elements.contains { $0.kind == .text } && share(draw(t.sample, under: Color(white: 0.5))) { r, g, b in abs(r - 0.5) + abs(g - 0.5) + abs(b - 0.5) > 0.15 } <= 0 }.map { "\($0.folder): \($0.name)" }
        check("думите на всяка тема се виждат", dark.isEmpty, dark)
        check("теми от ProPresenter", !themes.isEmpty && Set(themes.map(\.id)).count == themes.count, themes.count)
        let added = ProPresenterThemes.bring(workspace: ProPresenterPlaylists.activeWorkspace).count
        check("втори път не се повтарят", added == themes.count && ProPresenterThemes.bring(workspace: ProPresenterPlaylists.activeWorkspace).isEmpty, added)

        // 9. The panels, to look at.
        var demo = Slide(); demo.elements = [two]
        var pres = Presentation(name: "Проба", groups: [SlideGroup(name: "1", color: red, slides: [demo])])
        store.update(pres); pres = store.presentation(pres.id) ?? pres
        var star = SlideElement(kind: .shape, box: Box(x: 460, y: 240, w: 1000, h: 600)); star.shape = .star; star.fill = red; star.fillFade = TextGradient([red, blue]); star.stroke = .white; star.strokeWidth = 4; star.strokeDash = .dashed
        star.showWhen = ShowWhen(timerID: timer.id, timer: "UK Lang")
        var eff = two; eff.style?.gradient = TextGradient.presets[0].gradient; eff.style?.lineBox = { var l = LineBox(); l.fade = TextGradient([red, blue]); return l }(); eff.fill = red
        await panel(ObjectInspector(element: .constant(eff), theme: store.defaultTheme, onDelete: {}, onEditMedia: {}, previewBuild: {}), CGSize(width: 860, height: 1500), out, "панел-текст")
        await panel(ObjectInspector(element: .constant(star), theme: store.defaultTheme, onDelete: {}, onEditMedia: {}, previewBuild: {}), CGSize(width: 460, height: 1000), out, "панел-форма")
        await panel(RunMoreEditor(now: two.spans![0].look, change: { _ in }), CGSize(width: 330, height: 460), out, "панел-още")
        await panel(TemplatesPanel(presentation: .constant(pres), slide: .constant(demo)), CGSize(width: 580, height: 640), out, "панел-шаблони")
        await panel(ImportSheet(), CGSize(width: 560, height: 560), out, "панел-внос")
        let wasFull = UserDefaults.standard.bool(forKey: "editorFull")
        for full in [false, true] {
            UserDefaults.standard.set(full, forKey: "editorFull")
            await panel(EditorView(presentationID: pres.id), CGSize(width: 1280, height: 860), out, full ? "редактор-пълен" : "редактор")
        }
        UserDefaults.standard.set(wasFull, forKey: "editorFull")

        store.delete(pres.id)
        store.editShow { $0.timers.removeAll { $0.id == timer.id } }
        let bad = results.filter { $0["ok"] as? Bool != true }
        let j = try? JSONSerialization.data(withJSONObject: ["ok": results.count - bad.count, "all": results.count, "bad": bad, "results": results], options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
        try? j?.write(to: out.appendingPathComponent("report.json"))
        NSApp.terminate(nil)
    }

    /// Draws a view with its real controls, in a window that is never put on a screen.
    private static func panel<V: View>(_ v: V, _ size: CGSize, _ out: URL, _ name: String) async {
        let host = NSHostingView(rootView: v.frame(width: size.width, height: size.height, alignment: .topLeading).background(Signal.bg).environment(\.colorScheme, .dark))
        host.frame = CGRect(origin: .zero, size: size)
        let w = NSWindow(contentRect: host.frame, styleMask: .borderless, backing: .buffered, defer: true)
        w.appearance = NSAppearance(named: .darkAqua); w.isReleasedWhenClosed = false; w.contentView = host
        host.layoutSubtreeIfNeeded()
        try? await Task.sleep(nanoseconds: 350_000_000)
        host.layoutSubtreeIfNeeded()
        if let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) {
            host.cacheDisplay(in: host.bounds, to: rep)
            try? rep.representation(using: .png, properties: [:])?.write(to: out.appendingPathComponent(name + ".png"))
        }
        w.contentView = nil
    }
}
#endif
