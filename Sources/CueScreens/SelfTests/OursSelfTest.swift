// Our addition (not in Churchfront Screens): checks of what we add or repair. Debug builds only.
#if DEBUG
import AVFoundation
import AppKit
import IOSurface
import SyphonBridge
import CoreImage
import SwiftUI

/// CUESCREENS_OURSTEST=<out.json> on an empty test library: one true or false per check, as the other self-tests write them.
@MainActor
enum OursSelfTest {
    static var results: [String: Any] = [:]
    static func check(_ name: String, _ ok: Bool, _ note: Any? = nil) { results[name] = ok; if !ok, let note { results[name + " ?"] = "\(note)" } }
    static func wait(_ s: Double) async { try? await Task.sleep(nanoseconds: UInt64(s * 1e9)) }

    static func runIfAsked() {
        guard let out = ProcessInfo.processInfo.environment["CUESCREENS_OURSTEST"] else { return }
        Task { @MainActor in
            await wait(1)
            await stream(); nextItem(); language(); bulgarian(); bibles(); timers(); languages(); newLooks(); lights(); shelves(); bars(); await chooser(); await syphon(); effects(); arrivals(); paths(); rules(); branding(); outOfSight(); await glass(URL(fileURLWithPath: out).deletingLastPathComponent())
            try? JSONSerialization.data(withJSONObject: results, options: [.prettyPrinted, .sortedKeys]).write(to: URL(fileURLWithPath: out))
            NSApp.terminate(nil)
        }
    }

    /// Go Live with a stand-in for ffmpeg that quits at once (a wrong key), and one that takes everything. Nothing leaves this Mac.
    static func stream() async {
        let b = Broadcast.shared, dir = FileManager.default.temporaryDirectory.appendingPathComponent("ours-\(UUID().uuidString)")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        func fake(_ name: String, _ body: String) -> String {
            let u = dir.appendingPathComponent(name)
            try? "#!/bin/sh\n\(body)\n".write(to: u, atomically: true, encoding: .utf8)
            try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: u.path)
            return u.path
        }
        b.enabled = false; b.destination = .custom; b.customServer = "rtmp://127.0.0.1:9/none"
        setenv("CUESCREENS_FFMPEG", fake("quits", "echo 'no such key' >&2; exit 1"), 1)
        do { try b.startStreaming() } catch { check("stream.quits.starts", false, error) }
        await wait(1.5)
        check("stream.quits.stops", !b.streaming)
        check("stream.quits.says", b.lastError?.contains("no such key") == true, b.lastError ?? "nil")
        let got = dir.appendingPathComponent("got")
        setenv("CUESCREENS_FFMPEG", fake("takes", "exec wc -c > '\(got.path)'"), 1)
        do { try b.startStreaming() } catch { check("stream.takes.starts", false, error) }
        await wait(1.5)
        check("stream.takes.runs", b.streaming)
        b.stopStreaming(); await wait(1)
        let bytes = Int((try? String(contentsOf: got, encoding: .utf8))?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "") ?? 0
        check("stream.takes.frames", bytes > 10 * 1920 * 1080 * 4 && bytes % (1920 * 1080 * 4) == 0, bytes)
        unsetenv("CUESCREENS_FFMPEG")
        try? FileManager.default.removeItem(at: dir)
    }

    static func nextItem() {
        let store = Store.shared, live = Live.shared
        let a = Presentation(name: "Първа", kind: .song, groups: [SlideGroup(name: "Куплет", color: .grey, slides: [.text("а"), .text("б")])])
        let c = Presentation(name: "Втора", kind: .song, groups: [SlideGroup(name: "Куплет", color: .grey, slides: [.text("в")])])
        store.update(a); store.update(c)
        let pl = Playlist(name: "Следващ", items: [PlaylistItem(kind: .presentation(a.id)), PlaylistItem(kind: .header("Част")), PlaylistItem(kind: .media(MediaRef(path: "/x/Клип.mp4", kind: .video))),
                                                   PlaylistItem(kind: .placeholder("Обяви")), PlaylistItem(kind: .presentation(c.id))])
        store.editShow { $0.playlists.append(pl) }
        live.trigger(Live.Cue(presentationID: a.id, index: 0, playlistID: pl.id, itemIndex: 0))
        check("nextItem.media", live.nextItemTitle?.hasPrefix("Клип") == true, live.nextItemTitle ?? "nil")
        live.trigger(Live.Cue(presentationID: c.id, index: 0, playlistID: pl.id, itemIndex: 4))
        check("nextItem.last", live.nextItemTitle == nil, live.nextItemTitle ?? "nil")
        live.trigger(Live.Cue(presentationID: a.id, index: 0))
        check("nextItem.noPlaylist", live.nextItemTitle == nil, live.nextItemTitle ?? "nil")
        live.perform(.clearAll)
    }

    /// A picture as pixels, for comparing before and after.
    private static func pixels(_ i: CIImage) -> [UInt8] {
        let w = 320, h = 180
        var out = [UInt8](repeating: 0, count: w * h * 4)
        let fit = i.transformed(by: CGAffineTransform(scaleX: CGFloat(w) / i.extent.width, y: CGFloat(h) / i.extent.height))
        CIContext(options: [.cacheIntermediates: false]).render(fit, toBitmap: &out, rowBytes: w * 4, bounds: CGRect(x: 0, y: 0, width: w, height: h), format: .RGBA8, colorSpace: CGColorSpace(name: CGColorSpace.sRGB))
        return out
    }

    /// Every effect changes the picture, keeps its size and leaves no holes; nothing at 0.
    static func effects() {
        let r = CGRect(x: 0, y: 0, width: 640, height: 360)
        let g = CIFilter(name: "CILinearGradient", parameters: ["inputPoint0": CIVector(x: 0, y: 0), "inputPoint1": CIVector(x: 640, y: 360), "inputColor0": CIColor(red: 0.9, green: 0.3, blue: 0.1), "inputColor1": CIColor(red: 0.1, green: 0.4, blue: 0.8)])!.outputImage!
        let c = CIFilter(name: "CICheckerboardGenerator", parameters: ["inputWidth": 24, "inputColor0": CIColor(red: 1, green: 1, blue: 1, alpha: 0.5), "inputColor1": CIColor(red: 0, green: 0, blue: 0, alpha: 0.2)])!.outputImage!
        let base = c.composited(over: g).cropped(to: r), before = pixels(base)
        for k in MediaEffect.Kind.allCases {
            let img = MediaEffect(k).apply(base, scale: 0.33), after = pixels(img)
            let diff = zip(before, after).map { abs(Int($0) - Int($1)) }.reduce(0, +) / before.count
            let holes = stride(from: 3, to: after.count, by: 4).filter { after[$0] < 250 }.count
            check("effect.\(k.rawValue)", img.extent == r && diff >= 1 && holes == 0, "разлика \(diff), дупки \(holes), \(img.extent)")
            check("effect.\(k.rawValue).zero", pixels(MediaEffect(k, 0).apply(base, scale: 0.33)) == before)
        }
        var a = MediaAdjust(); a.effects = [MediaEffect(.invert, 1), MediaEffect(.tint, 0.7, color: .white)]
        let back = (try? JSONEncoder().encode(a)).flatMap { try? JSONDecoder().decode(MediaAdjust.self, from: $0) }
        check("effect.kept", back == a && a.needsFilter)
        check("effect.old", (try? JSONDecoder().decode(MediaAdjust.self, from: Data("{}".utf8)))?.effects.isEmpty == true)
        // Color burn: deep in the middle, plain at both ends.
        let burn = Transition(kind: .burn, duration: 1, direction: .right)
        let start = Transition.look(own: burn, enter: 1, next: burn, exit: 0, nextIsEmpty: false, opaque: true), mid = Transition.look(own: burn, enter: 1, next: burn, exit: 0.5, nextIsEmpty: false, opaque: true)
        let end = Transition.look(own: burn, enter: 1, next: nil, exit: nil, nextIsEmpty: false, opaque: true)
        check("burn", start.burn < 0.01 && mid.burn > 0.5 && end.burn < 0.01 && end.opacity > 0.999, "\(start.burn) \(mid.burn) \(end.burn)")
    }

    static func arrivals() {
        let t0 = Date(timeIntervalSinceReferenceDate: 1000)
        func at(_ s: Double) -> Date { t0.addingTimeInterval(s) }
        let own = Arrival(effect: .fade, duration: 1, delay: 0.5), second = Arrival(effect: .rise, duration: 1, press: 2)
        check("arrival.waits", own.pose(at: at(0.4), start: t0, clicks: [], end: nil).opacity == 0)
        check("arrival.in", own.pose(at: at(2), start: t0, clicks: [], end: nil).opacity > 0.999)
        check("arrival.press1", second.pose(at: at(60), start: t0, clicks: [at(5)], end: nil).opacity == 0)
        check("arrival.press2", second.pose(at: at(60), start: t0, clicks: [at(5), at(6)], end: nil).opacity > 0.999)
        check("arrival.noStart", second.pose(at: at(60), start: nil, clicks: [], end: nil).opacity == 1)
        var gone = own; gone.leaves = true
        check("arrival.leaves", gone.pose(at: at(12), start: t0, clicks: [], end: at(10)).opacity == 0 && own.pose(at: at(12), start: t0, clicks: [], end: at(10)).opacity > 0.999)
        // Three boxes one by one take three Nexts, then the slide changes.
        var s = Slide(), box = SlideElement(kind: .shape, box: Box(x: 0, y: 800, w: 100, h: 100)); box.fill = .white
        for y in [800.0, 200, 500] { var b = box; b.id = UUID(); b.box.y = y; s.elements.append(b) }
        s.elements.oneByOne(Set(s.elements.map(\.id)))
        check("oneByOne.order", s.elements.map { $0.arrival?.press } == [3, 1, 2], s.elements.map { $0.arrival?.press ?? 0 })
        let store = Store.shared, live = Live.shared
        let p = Presentation(name: "Едно по едно", kind: .song, groups: [SlideGroup(name: "Куплет", color: .grey, slides: [s, .text("край")])])
        store.update(p)
        live.trigger(Live.Cue(presentationID: p.id, index: 0))
        var seen: [Int] = []
        for _ in 0..<4 { live.perform(.next); seen.append((live.slide?.index ?? -1) * 10 + live.slideClicks.count) }
        check("oneByOne.next", seen == [1, 2, 3, 10], seen)
        live.perform(.clearAll)
        let copy = (try? JSONEncoder().encode(s)).flatMap { try? JSONDecoder().decode(Slide.self, from: $0) }
        check("oneByOne.kept", copy == s)
    }

    /// Black and white columns, as a picture and as a short video: a blur takes the contrast out of them.
    private static func columns(_ dir: URL) async -> (MediaRef, MediaRef)? {
        let W = 1920, H = 1080
        let png = dir.appendingPathComponent("ивици.png"), mov = dir.appendingPathComponent("ивици.mov")
        func draw(_ c: CGContext) { for i in 0..<48 { c.setFillColor(i % 2 == 0 ? .white : .black); c.fill(CGRect(x: i * 40, y: 0, width: 40, height: H)) } }
        guard let c = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        draw(c)
        guard let cg = c.makeImage() else { return nil }
        try? NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:])?.write(to: png)
        guard let w = try? AVAssetWriter(outputURL: mov, fileType: .mov) else { return nil }
        let i = AVAssetWriterInput(mediaType: .video, outputSettings: [AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: W, AVVideoHeightKey: H])
        let a = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: i, sourcePixelBufferAttributes: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA, kCVPixelBufferWidthKey as String: W, kCVPixelBufferHeightKey as String: H])
        w.add(i); w.startWriting(); w.startSession(atSourceTime: .zero)
        for f in 0..<50 {
            while !i.isReadyForMoreMediaData { await wait(0.004) }
            guard let pool = a.pixelBufferPool else { return nil }
            var pb: CVPixelBuffer?; CVPixelBufferPoolCreatePixelBuffer(nil, pool, &pb)
            guard let pb else { return nil }
            CVPixelBufferLockBaseAddress(pb, [])
            draw(CGContext(data: CVPixelBufferGetBaseAddress(pb), width: W, height: H, bitsPerComponent: 8, bytesPerRow: CVPixelBufferGetBytesPerRow(pb), space: CGColorSpace(name: CGColorSpace.sRGB)!,
                           bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!)
            CVPixelBufferUnlockBaseAddress(pb, [])
            a.append(pb, withPresentationTime: CMTime(value: CMTimeValue(f), timescale: 25))
        }
        i.markAsFinished(); await w.finishWriting()
        return (MediaRef(path: png.path, kind: .image), MediaRef(path: mov.path, kind: .video))
    }

    /// How far the brightest and darkest are apart in a part of a picture (0 to 1), away from its edges.
    private static func contrast(_ img: CIImage, _ x: ClosedRange<Double>) -> Double {
        let r = img.extent, part = CGRect(x: r.minX + r.width * x.lowerBound, y: r.minY + r.height * 0.3, width: r.width * (x.upperBound - x.lowerBound), height: r.height * 0.3).integral
        let ctx = CIContext(); let w = Int(part.width), h = Int(part.height)
        var px = [UInt8](repeating: 0, count: w * h * 4)
        ctx.render(img, toBitmap: &px, rowBytes: w * 4, bounds: part, format: .RGBA8, colorSpace: CGColorSpace(name: CGColorSpace.sRGB))
        var lo = 255, hi = 0
        for i in stride(from: 0, to: px.count, by: 4) { lo = min(lo, Int(px[i])); hi = max(hi, Int(px[i])) }
        return Double(hi - lo) / 255
    }

    private static func middle(_ i: CIImage, _ x: Double) -> Double {
        var px = [UInt8](repeating: 0, count: 4)
        CIContext().render(i, toBitmap: &px, rowBytes: 4, bounds: CGRect(x: (i.extent.width * x).rounded(), y: (i.extent.height / 2).rounded(), width: 1, height: 1), format: .RGBA8, colorSpace: CGColorSpace(name: CGColorSpace.sRGB))
        return Double(px[0]) / 255
    }

    /// Frosted glass, objects one by one and the color burn, as the video outputs and the windows draw them.
    static func glass(_ dir: URL) async {
        let store = Store.shared, live = Live.shared
        let tmp = dir.appendingPathComponent("стъкло-\(ProcessInfo.processInfo.processIdentifier)");      // two copies at once don't share a file
        try? FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
        try? FileManager.default.removeItem(at: tmp.appendingPathComponent("ивици.mov"))
        guard let (picture, video) = await columns(tmp) else { check("glass.setup", false); return }
        store.editShow { $0.slideTransition = Transition(kind: .cut, duration: 0, direction: .right); $0.mediaTransition = $0.slideTransition }
        guard let sc = store.show.screens.first(where: { $0.role == .audience }) else { check("glass.setup", false); return }
        let size = CGSize(width: 1920, height: 1080)
        let comp = FrameCompositor(screenID: sc.id, width: 1920, height: 1080, frameRate: 25, keying: false, placement: .init(screen: size, region: CGRect(origin: .zero, size: size)), stage: false)
        comp.start(); defer { comp.stop() }
        func frame(_ name: String? = nil) -> CIImage {
            guard let b = comp.renderFrame() else { return CIImage.empty() }
            let i = CIImage(cvPixelBuffer: b)
            if let name { try? NSBitmapImageRep(ciImage: i.transformed(by: CGAffineTransform(scaleX: 0.5, y: 0.5))).representation(using: .png, properties: [:])?.write(to: tmp.appendingPathComponent(name + ".png")) }
            return i
        }
        var pane = SlideElement(kind: .shape, box: Box(x: 0, y: 0, w: 960, h: 1080)); pane.fill = RGBA(r: 1, g: 1, b: 1, a: 0.1); pane.backdropBlur = 60
        var s = Slide(); s.elements = [pane]
        var late = SlideElement(kind: .shape, box: Box(x: 1300, y: 0, w: 620, h: 1080)); late.fill = RGBA(r: 1, g: 0, b: 0); late.arrival = Arrival(effect: .fade, duration: 0.2, press: 1)
        s.elements.append(late)
        let p = Presentation(name: "Стъкло", kind: .song, groups: [SlideGroup(name: "Куплет", color: .grey, slides: [s, .text("")])])
        store.update(p)

        let w = NSWindow(contentRect: NSRect(x: -9000, y: -9000, width: 960, height: 540), styleMask: [.borderless], backing: .buffered, defer: false)
        w.isReleasedWhenClosed = false
        w.contentView = NSHostingView(rootView: ScreenComposite(screenID: sc.id).frame(width: 960, height: 540))
        w.orderBack(nil); defer { w.close() }
        func shot(_ name: String) -> CIImage? {
            guard let v = w.contentView, let rep = v.bitmapImageRepForCachingDisplay(in: v.bounds) else { return nil }
            v.cacheDisplay(in: v.bounds, to: rep)
            try? rep.representation(using: .png, properties: [:])?.write(to: tmp.appendingPathComponent(name + ".png"))
            return CIImage(bitmapImageRep: rep)
        }

        for (name, m) in [("picture", picture), ("video", video)] {
            live.perform(.clearAll); await wait(0.3)
            live.playMedia(m, transition: Transition(kind: .cut, duration: 0, direction: .right))
            live.trigger(Live.Cue(presentationID: p.id, index: 0)); await wait(1.4)
            let f = frame("изход-\(name)"), a = contrast(f, 0.1...0.4), b = contrast(f, 0.52...0.66), c = contrast(f, 0.72...0.95)
            check("glass.\(name).output", a < 0.2 && b > 0.9, "под стъклото \(a), до него \(b)")
            check("arrival.\(name).hidden", c > 0.9, c)
            _ = shot("прозорец-\(name)")
            if m.kind == .image {
                let r = ImageRenderer(content: ScreenComposite(screenID: sc.id).frame(width: 960, height: 540)); r.scale = 1
                if let cg = r.cgImage {
                    let i = CIImage(cgImage: cg), a = contrast(i, 0.1...0.4), b = contrast(i, 0.52...0.66)
                    check("glass.picture.window", a < 0.2 && b > 0.9, "\(a) \(b)")
                    // The same grey in a window as on the video outputs.
                    let w = middle(i, 0.25), o = middle(f, 0.25)
                    check("glass.same", abs(w - o) < 0.03, "\(w) \(o)")
                }
            }
            if m.kind == .video {
                // A window's video is drawn by the system, not in this picture: the blur has to be on a layer above its player.
                var found: [String] = []
                func walk(_ l: CALayer, _ path: [String]) {
                    let me = path + ((l.filters ?? []).isEmpty ? [] : l.filters!.map { "\($0)" })
                    if l is AVPlayerLayer { found.append(me.joined(separator: " > ")) }
                    for x in l.sublayers ?? [] { walk(x, me) }
                }
                if let l = w.contentView?.layer { walk(l, []) }
                check("glass.video.window", found.contains { $0.lowercased().contains("blur") } && found.contains(""), found)
            }
            live.perform(.next); await wait(0.6)
            let g = frame("изход-\(name)-след")
            check("arrival.\(name).shown", contrast(g, 0.72...0.95) < 0.05, contrast(g, 0.72...0.95))
            check("arrival.\(name).stays", live.slide?.index == 0)
        }
        // Color burn half way: deeper than either picture.
        live.perform(.clearAll); await wait(0.3)
        let grey = MediaRef(path: "#7A5A4A", kind: .color), other = MediaRef(path: "#4A5A7A", kind: .color)
        live.playMedia(grey, transition: Transition(kind: .cut, duration: 0, direction: .right)); await wait(0.4); _ = frame()
        live.playMedia(other, transition: Transition(kind: .burn, duration: 2, direction: .right)); await wait(0.8)
        func tone(_ i: CIImage) -> [Int] { var px = [UInt8](repeating: 0, count: 4); CIContext().render(i, toBitmap: &px, rowBytes: 4, bounds: CGRect(x: 900, y: 500, width: 1, height: 1), format: .RGBA8, colorSpace: CGColorSpace(name: CGColorSpace.sRGB)); return px.prefix(3).map(Int.init) }
        let mid = tone(frame("изгаряне")); await wait(1.8); let end = tone(frame())
        check("burn.output", mid.reduce(0, +) < 0x7A + 0x5A + 0x4A - 60 && abs(end[0] - 0x4A) < 4 && abs(end[2] - 0x7A) < 4, "\(mid) \(end)")
        live.perform(.clearAll)
    }

    static func paths() {
        for k in ShapeKind.offered where k != .line {
            var e = SlideElement(kind: .shape, box: Box(x: 100, y: 100, w: 400, h: 300)); e.fill = .white; e.shape = k
            let r = CGRect(x: 0, y: 0, width: 400, height: 300), before = OutlineShape(element: e).path(in: r).boundingRect
            e.path = ShapePath(e); e.shape = .free
            let after = OutlineShape(element: e).path(in: r).boundingRect
            check("path.\(k.rawValue)", abs(before.minX - after.minX) + abs(before.minY - after.minY) + abs(before.width - after.width) + abs(before.height - after.height) < 2 && (e.path?.nodes.count ?? 0) >= 3, "\(before) \(after) \(e.path?.nodes.count ?? 0)")
        }
        var e = SlideElement(drawn: [.init(x: 200, y: 200), .init(x: 600, y: 200), .init(x: 400, y: 500)], closed: true)
        check("path.drawn", e.box == Box(x: 200, y: 200, w: 400, h: 300), e.box)
        e.path?.move(1, dx: 0.5, dy: 0); e.refitPath()
        check("path.moved", abs(e.box.w - 600) < 0.5 && abs(e.box.x - 200) < 0.5 && abs((e.path?.nodes[1].x ?? 0) - 1) < 0.01, e.box)
        e.path?.toggleCurve(0); let curved = e.path?.nodes[0].inX != nil; let b4 = OutlineShape.free(e.path!, in: CGRect(x: 0, y: 0, width: 100, height: 100)).boundingRect
        e.path?.split(after: 0); let af = OutlineShape.free(e.path!, in: CGRect(x: 0, y: 0, width: 100, height: 100)).boundingRect
        check("path.split", curved && e.path?.nodes.count == 4 && abs(b4.width - af.width) + abs(b4.minY - af.minY) < 0.5, "\(b4) \(af)")
        e.path?.remove(0); e.path?.remove(0); check("path.keeps3", e.path?.nodes.count == 3)
    }

    static func rules() {
        var r = ShowWhen(); r.what = .clock; r.from = 9 * 60; r.to = 13 * 60
        let day = Calendar.current.startOfDay(for: Date())
        check("rule.clock", r.holds(at: day.addingTimeInterval(10 * 3600)) && !r.holds(at: day.addingTimeInterval(14 * 3600)))
        r.from = 22 * 60; r.to = 6 * 60
        check("rule.night", r.holds(at: day.addingTimeInterval(23 * 3600)) && r.holds(at: day.addingTimeInterval(3 * 3600)) && !r.holds(at: day.addingTimeInterval(12 * 3600)))
        r.what = .look; r.state = .running; r.lookID = Store.shared.show.lookID
        let on = r.holds(); r.lookID = UUID(); check("rule.look", (Store.shared.show.lookID == nil || on) && !r.holds())
        r.what = .stream; check("rule.stream", !r.holds()); r.state = .stopped; check("rule.noStream", r.holds())
        r.what = .audio; check("rule.noAudio", r.holds())
        r.what = .video; check("rule.noVideo", r.holds())
        let old = try? JSONDecoder().decode(ShowWhen.self, from: Data(#"{"timer":"UK Lang","state":"left"}"#.utf8))
        check("rule.old", old?.what == .timer && old?.timer == "UK Lang" && old?.state == .left)
    }

    /// What only works, or only breaks, when the app speaks Bulgarian.
    static func bulgarian() {
        check("parts.verse", SongParts.english("Куплет 2") == "Verse 2" && SongParts.english("Предприпев") == "Pre-Chorus", SongParts.english("Куплет 2"))
        check("parts.name", SongParts.english("Крайъгълен камък") == "Крайъгълен камък" && SongParts.english("Мостът") == "Мостът")
        check("parts.same", SongParts.same("Припев", "Chorus") && SongParts.same("Chorus", "припев") && !SongParts.same("Куплет 1", "Verse 2"))
        check("parts.color", SlideGroup.defaultColor(for: "Припев") == SlideGroup.defaultColor(for: "Chorus"))
        func key(_ c: String, _ code: UInt16) -> String? {
            NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: 0, context: nil, characters: c, charactersIgnoringModifiers: c, isARepeat: false, keyCode: code)?.latinKey
        }
        check("key.latin", key("ц", 8) == "c" && key("в", 9) == "v" && key("c", 8) == "c", key("ц", 8) ?? "nil")
        check("listening.english", StatusText.listening("Listening on port 1025") && !StatusText.listening("Off") && !StatusText.listening("Can't listen on 1025"))
        L10n.testing("bg") {
            check("bg.speaks", L10n.t("Playlists") != "Playlists", L10n.t("Playlists"))
            let said = L10n.t("Listening on \("1025")")
            check("listening.bulgarian", said != "Listening on 1025" && StatusText.listening(said) && StatusText.listening("Listening on 1025") && !StatusText.listening(L10n.t("Off")), said)
            check("parts.local", SongParts.local("Verse") == "Куплет" && SongParts.local("Chorus") == "Припев", SongParts.local("Verse"))
            let page = RemotePage.html
            check("remote.bulgarian", page.contains("lang=\"bg\"") && !page.contains("[[") && !page.contains("Nothing live") && page.contains("data-c=\"clear all\""))
            // The scripts' own quotes are all still in pairs.
            check("remote.quotes", page.filter { $0 == "'" }.count == RemotePage.page.filter { $0 == "'" }.count)
        }
        check("bg.back", L10n.code == "en", L10n.code)
        check("remote.english", RemotePage.html.contains(">Nothing live<") && !RemotePage.html.contains("[["))
    }

    /// The list opens on its window, gives back the file picked and goes; cancelled, it gives nothing. On a window nobody can see.
    static func chooser() async {
        func pause() async { try? await Task.sleep(nanoseconds: 500_000_000) }
        let w = NSWindow(contentRect: CGRect(x: -30_000, y: -30_000, width: 700, height: 700), styleMask: .borderless, backing: .buffered, defer: false)
        w.isReleasedWhenClosed = false; w.alphaValue = 0; w.orderBack(nil)
        let m = MediaRef(path: "/a/Поклон.jpg", kind: .image); var got: [MediaRef] = []
        func view() -> MediaChooserView? { (w.attachedSheet?.contentView as? NSHostingView<MediaChooserView>)?.rootView }
        MediaChooser.open(MediaChooser.seen, on: w) { got.append($0) }; await pause()
        check("chooser.opens", view()?.kinds == MediaChooser.seen && w.attachedSheet?.alphaValue == 0)
        view()?.done(m); await pause()
        check("chooser.picks", got == [m] && w.attachedSheet == nil, "\(got.count)")
        MediaChooser.open([.audio], on: w) { got.append($0) }; await pause()
        let second = view() != nil; view()?.done(nil); await pause()
        check("chooser.cancel", second && got == [m] && w.attachedSheet == nil)
        w.close()
    }

    /// The bar takes the fullest step that fits its width, the narrowest until all are measured or when none fits.
    static func bars() {
        typealias F = FirstThatFits<EmptyView, EmptyView>
        let needs: [Int: CGFloat] = [0: 1400, 1: 1200, 2: 1100, 3: 1000, 4: 700]
        let got = [1500, 1400, 1399, 1150, 1000, 800, 300].map { F.step(needs, steps: 5, width: $0) }
        check("bar.steps", got == [0, 0, 1, 2, 3, 4, 4], "\(got)")
        let bin = [MediaRef(path: "/a/Звезда син фон.mp4", kind: .video), MediaRef(path: "/a/Поклон.jpg", kind: .image), MediaRef(path: "/a/Звезда.mp3", kind: .audio)]
        check("chooser.kinds", MediaChooser.list(bin, MediaChooser.seen, "").map(\.name) == [bin[0].name, bin[1].name] && MediaChooser.list(bin, [.audio], "") == [bin[2]])
        check("chooser.search", MediaChooser.list(bin, MediaChooser.any, "фон ЗВЕЗДА") == [bin[0]] && MediaChooser.list(bin, MediaChooser.seen, "няма").isEmpty)
        // The name on screen may be in any script; the network name stays in plain letters. A new bundle id takes the settings of the one before it.
        check("name.shown", AppIdentity.name == "Светлина - Екрани" && LibraryLocation.folderName == AppIdentity.name, AppIdentity.name)
        check("name.plain", AppIdentity.latin.allSatisfy { $0.isASCII && $0.isLetter } && AppIdentity.latin == "Screens" && AppIdentity.bundleID == "bg.svetlina.screens", AppIdentity.latin)
        takesSettingsOver()
        check("name.remote", RemotePage.html.contains("<title>\(ChurchBrand.shown.htmlName) Remote</title>"))
        check("bar.unmeasured", F.step([0: 100], steps: 5, width: 1500) == 4 && F.step(needs, steps: 5, width: 0) == 4)
    }

    /// The settings of the earlier bundle id come over once, never over what is set here, and without the bookkeeping.
    static func takesSettingsOver() {
        let suite = "screens-test-\(UUID().uuidString)"
        guard let d = UserDefaults(suiteName: suite) else { return check("name.settings", false) }
        defer { d.removePersistentDomain(forName: suite) }
        d.set("mine", forKey: "uiMode")
        Migration.takeOver(["uiMode": "old", "thumbSize": 210, "keychainMigrated.x": true, "migratedToCueScreens": true], into: d)
        let first = d.string(forKey: "uiMode") == "mine" && d.integer(forKey: "thumbSize") == 210 && d.object(forKey: "keychainMigrated.x") == nil && d.object(forKey: "migratedToCueScreens") == nil
        Migration.takeOver(["later": 1], into: d)
        check("name.settings", first && d.object(forKey: "later") == nil && Migration.oldBundleIDs.first == AppIdentity.earlierBundleID)
    }

    /// A test copy can't be seen and never stands in for the app the operator has open.
    static func outOfSight() {
        check("test.noDock", TestCopy.on && NSApp.activationPolicy() == .accessory, NSApp.activationPolicy().rawValue)
        check("test.unseen", !NSApp.windows.isEmpty && NSApp.windows.allSatisfy { $0.alphaValue == 0 || !TestCopy.isOnAScreen($0) }, NSApp.windows.filter { $0.alphaValue != 0 }.map(\.title))
        check("test.noBridge", MCPBridge.shared.port == 0)
        func info(_ pid: Int) -> Data { Data(#"{"port":5,"token":"x","pid":\#(pid)}"#.utf8) }
        let open: (Int) -> Bool = { $0 == 7 }
        // What Settings says about the connector: ours by its own name, switched off or on, and nobody else's.
        let c = FileManager.default.temporaryDirectory.appendingPathComponent("claude-\(UUID().uuidString)"), fm = FileManager.default
        func put(_ path: String, _ text: String) { let u = c.appendingPathComponent(path); try? fm.createDirectory(at: u.deletingLastPathComponent(), withIntermediateDirectories: true); try? Data(text.utf8).write(to: u) }
        var seen = [Connector.standing(in: c)]
        put("Claude Extensions/local.mcpb.a.churchfront-screens/manifest.json", #"{"name":"churchfront-screens"}"#); seen.append(Connector.standing(in: c))
        let mine = "Claude Extensions/local.mcpb.b.screens/manifest.json", now = #"{"name":"screens","version":"\#(AppIdentity.connectorVersion)"}"#
        put(mine, now); seen.append(Connector.standing(in: c))
        put("Claude Extensions Settings/local.mcpb.b.screens.json", #"{"isEnabled":false}"#); seen.append(Connector.standing(in: c))
        put("Claude Extensions Settings/local.mcpb.b.screens.json", #"{"isEnabled":true}"#); seen.append(Connector.standing(in: c))
        put(mine, #"{"name":"screens","version":"0.2.2"}"#); seen.append(Connector.standing(in: c))
        check("connector.standing", seen == [.missing, .missing, .added, .off, .added, .old], seen)
        let made = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Connector/manifest.json")
        let m = (try? Data(contentsOf: made)).flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }
        check("connector.name", m?["name"] as? String == AppIdentity.connector && m?["version"] as? String == AppIdentity.connectorVersion, "\(m?["name"] ?? "nil") \(m?["version"] ?? "nil")")
        check("bridge.own", MCPBridge.infoFile.path.hasSuffix("/Screens/bridge.json") && !EnginePaths.dir.path.contains("CueScreens"), EnginePaths.dir.path)
        check("bridge.lost", MCPBridge.isLost(nil, alive: open) && MCPBridge.isLost(Data("x".utf8), alive: open) && MCPBridge.isLost(info(8), alive: open) && !MCPBridge.isLost(info(7), alive: open))
    }

    /// A church's own look: nothing given is exactly the standard one, a colour is always readable and never on air's or next's, and a bad file harms nothing.
    static func branding() {
        typealias B = ChurchBrand
        let std = B.Palette.standard, fm = FileManager.default
        check("brand.standard", B().palette == std && B().name == AppIdentity.name && B().upper == "Светлина" && B().lower == "Екрани")
        check("brand.signal", RGBA(Signal.accent).hexString == B.colours.accent.hexString && RGBA(Signal.bg).hexString == B.colours.bg.hexString
              && RGBA(Signal.accentSoft).hexString == B.colours.accentSoft.hexString && Signal.rSM == B.colours.rSM)
        check("brand.tallies", B.tallies.onAir.hexString == RGBA(Signal.program).hexString && B.tallies.next.hexString == RGBA(Signal.preview).hexString)
        // Every hue, pale to full, dark to bright.
        var bad: [String] = [], refused = 0, shownRed: [String] = []
        for h in stride(from: 0.0, to: 360, by: 6) { for s in [0.0, 0.1, 0.3, 0.6, 1] { for v in [0.0, 0.2, 0.5, 0.8, 1] {
            let hex = RGBA(h: h / 360, s: s, b: v).hexString
            switch B.verdict(hex) {
            case .onAir, .next: refused += 1
            case .fine(let c), .lighter(let c):
                var look = B(); look.colour = hex
                for g in B.Ground.allCases {
                    look.ground = g; let p = look.palette
                    if p.accent.contrast(p.onAction) < 7 || p.accent.contrast(p.surfaceRaised) < 4.5 || p.accent.contrast(p.accentSoft) < 4.5
                        || RGBA(Signal.ink).contrast(p.accentSoft) < 7 || p.accentStrong.contrast(p.bg) < 3 || p.actionHover.contrast(p.onAction) < 5 { bad.append("\(hex) \(g)") }
                }
                let hsb = c.hsb, deg = hsb.h * 360
                if hsb.s >= 0.35, deg < 20 || deg > 346 { shownRed.append(hex) }
            }
        } } }
        check("brand.readable", bad.isEmpty, bad.prefix(8)); check("brand.notRed", shownRed.isEmpty, shownRed.prefix(8)); check("brand.mostAllowed", refused > 50 && refused < 400, refused)
        check("brand.red", B.verdict("#C1121F") == .onAir && B.verdict("#EF4136") == .onAir && B.verdict("#800020") == .onAir)
        check("brand.next", B.verdict("#4FD8C4") == .next)
        check("brand.presets", BrandSettings.presets.allSatisfy { p in p.hex.map { if case .fine(let c) = B.verdict($0) { return c.hexString == $0 }; return false } ?? true },
              BrandSettings.presets.compactMap { p in p.hex.map { "\(p.name) \(B.verdict($0))" } })
        if case .lighter(let c) = B.verdict("#1E3A8A") { check("brand.lighter", abs(c.hsb.h - RGBA(hex: "#1E3A8A")!.hsb.h) < 0.03 && c.luminance > 0.3, c.hexString) } else { check("brand.lighter", false) }
        var red = B(); red.colour = "#FF0000"; check("brand.redFile", red.palette == std)
        // The second colour: with the main one until picked, only its own two places, and readable beside any main one.
        var two = B(); two.colour = "#EBC765"; let alone = two.palette; two.second = "#8FB4FF"; let pair = two.palette
        check("brand.second", pair.accent == alone.accent && pair.actionHover == alone.actionHover && pair.accentSoft != alone.accentSoft && pair.accentStrong != alone.accentStrong
              && abs(pair.accentSoft.hsb.h - RGBA(hex: "#8FB4FF")!.hsb.h) < 0.03, "\(pair.accentSoft.hexString) \(pair.accentStrong.hexString)")
        two.second = "#C1121F"; check("brand.secondRed", two.palette == alone)
        var dim: [String] = []
        for m in stride(from: 0.0, to: 360, by: 24) { for n in stride(from: 0.0, to: 360, by: 24) { for s in [0.0, 0.5, 1] {
            two.colour = RGBA(h: m / 360, s: 1, b: 1).hexString; two.second = RGBA(h: n / 360, s: s, b: 0.9).hexString; let p = two.palette
            if p.accent.contrast(p.accentSoft) < 4.5 || RGBA(Signal.ink).contrast(p.accentSoft) < 7 || p.accentStrong.contrast(p.bg) < 3 { dim.append("\(two.colour!) \(two.second!)") }
        } } }
        check("brand.secondReadable", dim.isEmpty, dim.prefix(6))
        var look = B(); look.corners = .straight; check("brand.corners", look.palette.rSM == 0 && look.palette.accent == std.accent)
        look.corners = .round; look.ground = .warm; check("brand.warm", look.palette.rSM > 4 && look.palette.bg.r > look.palette.bg.b && look.palette.surfaceRaised.luminance < 0.04)
        // The name: one line, short, and harmless in a web page.
        check("brand.name", B.cleaned("  Църква\n „Светлина“   и много още думи ") == "Църква „Светлина“", B.cleaned("  Църква\n „Светлина“   и много още думи "))
        look.church = "A&B <b>'x'"; check("brand.html", look.htmlName == "A&amp;B &lt;b&gt;&#39;x&#39; - Екрани" && look.name.hasSuffix(" - Екрани"), look.htmlName)
        // On disk.
        let root = fm.temporaryDirectory.appendingPathComponent("brand-\(UUID().uuidString)")
        try? fm.createDirectory(at: B.folder(root), withIntermediateDirectories: true)
        check("brand.none", B.load(root) == .standard && B.logo(root) == nil)
        func file(_ t: String) -> B { try? Data(t.utf8).write(to: B.file(root)); return B.load(root) }
        check("brand.damaged", file("{ not json") == .standard && file("[1,2]") == .standard)
        let half = file(#"{"church":"Надежда","colour":"nonsense","ground":"purple","corners":"round","layout":"mine"}"#)
        check("brand.partly", half.church == "Надежда" && half.colour == nil && half.ground == .neutral && half.corners == .round, half)
        var kept = B(); kept.church = "Нов живот"; kept.colour = "#EBC765"; kept.second = "#8FB4FF"; kept.ground = .cool; kept.corners = .straight
        try? kept.save(root); check("brand.kept", B.load(root) == kept)
        func picture(_ w: Int, _ h: Int, _ c: NSColor) -> URL {
            let r = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: h, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                     colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
            NSGraphicsContext.saveGraphicsState(); NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: r); c.setFill(); NSRect(x: w / 4, y: h / 4, width: w / 2, height: h / 2).fill()
            NSGraphicsContext.restoreGraphicsState()
            let u = root.appendingPathComponent("in-\(w).png"); try? r.representation(using: .png, properties: [:])!.write(to: u); return u
        }
        do {
            try B.setLogo(from: picture(2400, 1200, NSColor(srgbRed: 0.05, green: 0.08, blue: 0.2, alpha: 1)), root: root)
            let l = B.logo(root), r = l?.representations.first
            check("brand.logoSmall", r?.pixelsWide == 512 && r?.pixelsHigh == 256, "\(r?.pixelsWide ?? 0)x\(r?.pixelsHigh ?? 0)"); check("brand.plate", l.map(B.needsPlate) == true)
            try B.setLogo(from: picture(64, 64, .white), root: root)
            check("brand.logoAsIs", B.logo(root)?.representations.first?.pixelsWide == 64); check("brand.noPlate", B.logo(root).map(B.needsPlate) == false)
        } catch { check("brand.logo", false, error) }
        let words = root.appendingPathComponent("words.png"); try? Data("words".utf8).write(to: words)
        do { try B.setLogo(from: words, root: root); check("brand.notPicture", false) } catch { check("brand.notPicture", B.logo(root)?.representations.first?.pixelsWide == 64) }
        // Moving the library takes the look along; the credits stay whatever the look.
        try? Data("{}".utf8).write(to: root.appendingPathComponent("show.json"))
        let moved = fm.temporaryDirectory.appendingPathComponent("moved-\(UUID().uuidString)"); try? LibraryLocation.copyLibrary(from: root, to: moved)
        check("brand.moves", B.load(moved) == kept && B.logo(moved) != nil); check("brand.credits", Notices.text.contains("Churchfront LLC"))
        check("brand.remote", RemotePage.html.contains("--accent: \(B.colours.accent.hexString);") && RemotePage.html.contains("--bg: \(B.colours.bg.hexString);"))
    }

    /// Pictures in memory have a ceiling, the ones in use stay, and one still on a screen isn't read again.
    static func shelves() {
        func pic() -> NSImage { let r = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 512, pixelsHigh: 512, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                                         colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!; let i = NSImage(size: NSSize(width: 512, height: 512)); i.addRepresentation(r); return i }
        let s = PictureShelf<Int>(megabytes: 4)                       // four of these pictures
        let first = pic(); s.keep(first, as: 0)
        for n in 1...20 { autoreleasepool { s.keep(pic(), as: n); _ = s[1] } }
        check("shelf.ceiling", s.held.bytes <= s.limit && s.held.count == s.limit / (512 * 512 * 4), "\(s.held)")
        check("shelf.used", s[1] != nil && s[20] != nil)
        check("shelf.gone", s[5] == nil)
        check("shelf.onScreen", s[0] === first)
        let big = PictureShelf<Int>(megabytes: 0); big.keep(first, as: 1); check("shelf.newest", big[1] === first && big.held.count == 1)
        let lib = MediaLibrary.shared, tiny = NSImage(size: NSSize(width: 1, height: 1))
        lib.add(tiny, "/проба/пази", thumb: false)
        for n in 0..<MediaLibrary.mostStills * 2 { lib.add(tiny, "/проба/\(n)", thumb: false); _ = lib.still(MediaRef(path: "/проба/пази", kind: .image)) }
        check("stills.ceiling", lib.stills.count <= MediaLibrary.mostStills && lib.stills["/проба/пази"] != nil && lib.stills["/проба/0"] == nil, "\(lib.stills.count)")
    }

    /// The link to Churchfront Lights stays as it came: the picture in the agreed file, and the file gone when sharing stops.
    static func lights() {
        check("lights.appID", LightsShareOutputs.cueLightsBundleID == "com.churchfront.cuelights")
        check("lights.folder", FrameShareWriter.path(for: "LED Wall").path.hasSuffix("Application Support/Churchfront Frame Share/LED Wall.frame"))
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("screens-\(UUID().uuidString).frame")
        var made: CVPixelBuffer?
        CVPixelBufferCreate(nil, 64, 36, kCVPixelFormatType_32BGRA, nil, &made)
        guard let b = made else { return check("lights.buffer", false) }
        CVPixelBufferLockBaseAddress(b, []); memset(CVPixelBufferGetBaseAddress(b)!, 0x5A, CVPixelBufferGetBytesPerRow(b) * 36); CVPixelBufferUnlockBaseAddress(b, [])
        let w = FrameShareWriter(url: url, premultiplied: true); w.deliver(b); w.deliver(b)
        let d = (try? Data(contentsOf: url)) ?? Data()
        func n(_ at: Int) -> UInt32 { d.count < at + 4 ? 0 : d.subdata(in: at..<at + 4).enumerated().reduce(0) { $0 | UInt32($1.element) << (8 * $1.offset) } }
        check("lights.header", d.prefix(4) == Data("CFFS".utf8) && n(4) == 1 && n(8) == 64 && n(12) == 36 && n(20) == 1, "\(d.count) \(n(4)) \(n(8)) \(n(12)) \(n(20))")
        check("lights.whole", d.count == 64 + Int(n(16)) * 36 && n(24) > 0 && n(24) % 2 == 0 && d.last == 0x5A, "\(n(24))")
        w.close()
        check("lights.gone", !FileManager.default.fileExists(atPath: url.path))
    }

    /// A new look keeps the foyer on its own: a screen a look doesn't name shows everything, songs too.
    static func newLooks() {
        let store = Store.shared, before = store.show
        defer { store.editShow { $0 = before } }
        let foyer = ScreenConfig(name: "Фоайе – проба", role: .audience, width: 1920, height: 1080)
        var look = store.currentLook; look.screens[foyer.id] = ScreenLook(layers: [.media, .announcements])
        for s in before.screens where s.role != .stage { var l = look.look(for: s.id); l.layers.remove(.announcements); look.screens[s.id] = l }
        store.editShow { s in s.screens.append(foyer); if let i = s.looks.firstIndex(where: { $0.id == look.id }) { s.looks[i] = look } }
        check("newlook.apart", store.announcementsApart)
        let new = store.newLook("Нов")
        check("newlook.foyer", new.look(for: foyer.id).layers == [.media, .announcements], "\(new.look(for: foyer.id).layers)")
        check("newlook.wall", before.screens.filter { $0.role != .stage }.allSatisfy { new.look(for: $0.id).layers.contains(.slide) })
        store.editShow { $0.looks.append(new); $0.lookID = new.id }
        check("newlook.stays", store.announcementsApart)
    }

    /// Every language in the list can be picked and has its file; one there is no file for falls back to English.
    static func languages() {
        for l in L10n.languages {
            check("language.\(l.code)", L10n.resolve(l.code) == l.code, L10n.resolve(l.code))
        }
        check("language.unknown", L10n.resolve("xx") == "en", L10n.resolve("xx"))
        check("language.picked", L10n.wanted(fixed: nil, picked: nil) == "en" && L10n.wanted(fixed: nil, picked: "bg") == "bg" && L10n.wanted(fixed: "en", picked: "bg") == "en")
        check("language.first", L10n.standard == "en" && L10n.languages.first?.code == "en")
        let bg = DateFormatter.dateFormat(fromTemplate: "jmm", options: 0, locale: Locale(identifier: AppFormat.english(region: "BG"))) ?? ""
        check("language.region", bg.contains("H") && AppFormat.english(region: "XX") == "en_GB" && AppFormat.english(region: "US") == "en_US" && AppFormat.english(region: nil) == "en_US", bg)
        check("language.system", L10n.languages.contains { $0.code == L10n.resolve("system") }, L10n.resolve("system"))
    }

    /// Syphon out: a picture another program can take. The other program here is a small client in this same copy.
    static func syphon() async {
        func pixel(_ s: IOSurfaceRef, _ x: Int, _ y: Int) -> [UInt8] {
            IOSurfaceLock(s, .readOnly, nil); defer { IOSurfaceUnlock(s, .readOnly, nil) }
            let p = IOSurfaceGetBaseAddress(s).assumingMemoryBound(to: UInt8.self) + y * IOSurfaceGetBytesPerRow(s) + x * 4
            return [p[2], p[1], p[0], p[3]]
        }
        func until<T>(_ s: Double, _ f: () -> T?) async -> T? {
            let end = Date().addingTimeInterval(s)
            while Date() < end { if let v = f() { return v }; try? await Task.sleep(nanoseconds: 100_000_000) }
            return f()
        }
        let name = "Screens " + UUID().uuidString.prefix(6)
        guard let server = syphon_open(name) else { return check("syphon.open", false) }
        let sink = SyphonSink(server: server)
        var made: CVPixelBuffer?
        CVPixelBufferCreate(nil, 320, 96, kCVPixelFormatType_32BGRA, [kCVPixelBufferIOSurfacePropertiesKey as String: [String: Any]()] as CFDictionary, &made)
        guard let pb = made else { return check("syphon.buffer", false) }
        CVPixelBufferLockBaseAddress(pb, [])
        let base = CVPixelBufferGetBaseAddress(pb)!.assumingMemoryBound(to: UInt8.self), row = CVPixelBufferGetBytesPerRow(pb)
        for y in 0..<96 { for x in 0..<320 { let p = base + y * row + x * 4; p[0] = y < 48 ? 0 : 255; p[1] = 0; p[2] = y < 48 ? 255 : 0; p[3] = 255 } }     // red over blue
        CVPixelBufferUnlockBaseAddress(pb, [])
        sink.deliver(pb)
        check("syphon.idle", !sink.taken)
        guard let client = await until(4, { syphon_find(name) }) else { sink.close(); return check("syphon.seen", false) }
        check("syphon.taken", await until(3) { sink.taken ? true : nil } == true)
        sink.deliver(pb)
        let got = await until(3) { syphon_newest(client) }
        check("syphon.size", got.map { [IOSurfaceGetWidth($0), IOSurfaceGetHeight($0)] } == [320, 96], got.map { "\(IOSurfaceGetWidth($0))×\(IOSurfaceGetHeight($0))" } ?? "nil")
        // Syphon's first row is the bottom one.
        check("syphon.upright", got.map { pixel($0, 10, 4) } == [0, 0, 255, 255] && got.map { pixel($0, 10, 90) } == [255, 0, 0, 255], got.map { "\(pixel($0, 10, 4)) \(pixel($0, 10, 90))" } ?? "nil")
        syphon_let_go(client)
        check("syphon.left", await until(3) { sink.taken ? nil : true } == true)
        sink.close()
        check("syphon.gone", await until(3) { syphon_find(name) == nil ? true : nil } == true)

        // A screen of the show, at the wall's own size.
        let store = Store.shared, before = store.show
        var wall = ScreenConfig(name: "Проба", output: .syphon(name: name + " wall", alpha: false), width: 5120, height: 1536)
        store.show.screens.append(wall)
        SyphonOutputs.shared.sync(screens: [wall])
        check("syphon.running", SyphonOutputs.shared.running[wall.id] != nil)
        if let c = await until(4, { syphon_find(name + " wall") }) {
            let pic = await until(4) { syphon_newest(c) }
            check("syphon.wall", pic.map { [IOSurfaceGetWidth($0), IOSurfaceGetHeight($0)] } == [5120, 1536], pic.map { "\(IOSurfaceGetWidth($0))×\(IOSurfaceGetHeight($0))" } ?? "nil")
            check("syphon.in.use", SyphonOutputs.shared.taken(wall.id))
            syphon_let_go(c)
        } else { check("syphon.wall", false, "не се вижда") }
        wall.enabled = false; SyphonOutputs.shared.sync(screens: [wall])
        check("syphon.off", SyphonOutputs.shared.running.isEmpty)
        // It is saved and read back.
        let data = try? JSONEncoder().encode(wall); check("syphon.saved", data.flatMap { try? JSONDecoder().decode(ScreenConfig.self, from: $0) }?.output == wall.output)
        store.show = before
    }

    /// Bibles from every kind of file we read: the same five verses must come out the same.
    static func bibles() {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("bibles-\(UUID().uuidString)")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        // Made up for the check: verse n of chapter c says "Стих c n.".
        let books: [(osis: String, usfm: String, n: Int, bg: String)] = [("Gen", "GEN", 1, "Битие"), ("Ps", "PSA", 19, "Псалми"), ("John", "JHN", 43, "Йоан"), ("1Cor", "1CO", 46, "1 Коринтяни"), ("Jude", "JUD", 65, "Юда")]
        func chapters(_ b: Int) -> ClosedRange<Int> { b == 65 ? 1...1 : 1...3 }
        func each(_ f: (Int, Int, String) -> String, _ n: Int, _ wrap: (Int, String) -> String) -> String {
            chapters(n).map { c in wrap(c, (1...4).map { f(c, $0, "Стих \(c) \($0) за Бога.") }.joined()) }.joined()
        }
        let files: [(String, String)] = [
            ("osis.xml", "<?xml version=\"1.0\"?><osis><osisText osisIDWork=\"ПР\" xml:lang=\"bg\"><header><work osisWork=\"ПР\"><title>Пробна Библия</title><rights>За проба</rights></work></header>" + books.map { b in
                "<div type=\"book\" osisID=\"\(b.osis)\"><title>Заглавие</title>" + each({ c, v, t in "<verse osisID=\"\(b.osis).\(c).\(v)\">\(t)<note>бележка</note></verse>" }, b.n) { "<chapter osisID=\"\(b.osis).\($0)\">\($1)</chapter>" } + "</div>" }.joined() + "</osisText></osis>"),
            ("miles.xml", "<?xml version=\"1.0\"?><osis><osisText xml:lang=\"bg\">" + books.map { b in
                "<div type=\"book\" osisID=\"\(b.osis)\">" + each({ c, v, t in "<verse sID=\"\(b.osis).\(c).\(v)\" osisID=\"\(b.osis).\(c).\(v)\"/>\(t)<verse eID=\"\(b.osis).\(c).\(v)\"/>" }, b.n) { "<chapter sID=\"\(b.osis).\($0)\" osisID=\"\(b.osis).\($0)\"/>\($1)<chapter eID=\"\(b.osis).\($0)\"/>" } + "</div>" }.joined() + "</osisText></osis>"),
            ("usfx.xml", "<?xml version=\"1.0\"?><usfx><languageCode>bul</languageCode>" + books.map { b in
                "<book id=\"\(b.usfm)\"><id id=\"\(b.usfm)\">име</id><h>\(b.bg)</h>" + each({ c, v, t in "<v id=\"\(v)\" bcv=\"\(b.usfm).\(c).\(v)\"/>\(t)<f caller=\"+\">бележка</f><ve/>" }, b.n) { "<c id=\"\($0)\"/><p>\($1)</p>" } + "</book>" }.joined() + "</usfx>"),
            ("zefania.xml", "<?xml version=\"1.0\"?><XMLBIBLE biblename=\"Пробна Библия\"><INFORMATION><title>Пробна Библия</title><language>BUL</language></INFORMATION>" + books.map { b in
                "<BIBLEBOOK bnumber=\"\(b.n)\" bname=\"\(b.bg)\">" + each({ _, v, t in "<VERS vnumber=\"\(v)\">\(t)</VERS>" }, b.n) { "<CHAPTER cnumber=\"\($0)\">\($1)</CHAPTER>" } + "</BIBLEBOOK>" }.joined() + "</XMLBIBLE>"),
            ("opensong.xml", "<?xml version=\"1.0\"?><bible>" + books.map { b in
                "<b n=\"\(b.bg)\">" + each({ _, v, t in "<v n=\"\(v)\">\(t)</v>" }, b.n) { "<c n=\"\($0)\">\($1)</c>" } + "</b>" }.joined() + "</bible>"),
            ("lines.txt", books.map { b in each({ c, v, t in "\(b.bg) \(c):\(v) \(t)\n" }, b.n) { $1 } }.joined()),
            ("table.csv", books.map { b in each({ c, v, t in "\(b.n),\(c),\(v),\"\(t)\"\n" }, b.n) { $1 } }.joined()),
        ]
        let usfm = dir.appendingPathComponent("usfm"); try? FileManager.default.createDirectory(at: usfm, withIntermediateDirectories: true)
        for b in books {
            try? ("\\id \(b.usfm) Проба\r\n\\h \(b.bg)\r\n\\toc1 \(b.bg)\r\n\\mt1 \(b.bg)\r\n" + each({ _, v, t in "\\v \(v) \(t)\\f + \\ft бележка\\f*\r\n" }, b.n) { "\\c \($0)\r\n\\s1 Заглавие\r\n\\p\r\n\($1)" })
                .write(to: usfm.appendingPathComponent("\(b.n)-\(b.usfm).usfm"), atomically: true, encoding: .utf8)
        }
        var good: Bible.File?
        for (name, text) in files + [("usfm", "")] {
            let u = dir.appendingPathComponent(name)
            if !text.isEmpty { try? text.write(to: u, atomically: true, encoding: .utf8) }
            do {
                let f = try BibleImport.read(u), b = Bible(f)
                let got = try b.passages("Йоан 3:2-3; Пс 2; 1 Кор 1:4; Юда 2")
                let words = got.map { $0.verses.map(\.text).joined(separator: " ") }
                let ok = f.books.count == 5 && f.language == "bg" && words == ["Стих 3 2 за Бога. Стих 3 3 за Бога.", "Стих 2 1 за Бога. Стих 2 2 за Бога. Стих 2 3 за Бога. Стих 2 4 за Бога.", "Стих 1 4 за Бога.", "Стих 1 2 за Бога."]
                    && got.map(\.reference) == ["Йоан 3:2–3", "Псалм 2", "1 Коринтяни 1:4", "Юда 1:2"]
                check("bible.\(name)", ok, "\(f.books.map { "\($0.name)/\($0.chapters.map(\.count))" }) \(f.language ?? "-") \(got.map(\.reference)) \(words)")
                if name == "osis.xml" { good = f; check("bible.meta", f.translation == "Пробна Библия" && f.abbreviation == "ПР" && f.rights == "За проба", "\(f.translation) \(f.abbreviation)") }
            } catch { check("bible.\(name)", false, error.localizedDescription) }
        }
        // The old Windows letters, and files that are no Bible.
        let old = dir.appendingPathComponent("old.txt")
        try? files[5].1.data(using: .windowsCP1251)?.write(to: old)
        check("bible.cp1251", (try? BibleImport.read(old))?.books.count == 5)
        let none = dir.appendingPathComponent("none.txt"); try? "Днес времето е хубаво.\nУтре – също.".write(to: none, atomically: true, encoding: .utf8)
        check("bible.none", (try? BibleImport.read(none)) == nil)

        // King James still answers as before, in both languages.
        let k = Bible.kjv
        check("kjv.english", (try? k.passages("jn 3:16; 1 Cor 13:4-7; ps 23"))?.map(\.reference) == ["John 3:16", "1 Corinthians 13:4–7", "Psalm 23"], (try? k.passages("jn 3:16; 1 Cor 13:4-7; ps 23"))?.map(\.reference) ?? [])
        check("kjv.bulgarian", (try? k.passages("Йоан 3:16; 1 Кор. 13:4-7; Откр 22:21; 3 Царе 1:1; 1 Царе 1:1"))?.map(\.reference) == ["John 3:16", "1 Corinthians 13:4–7", "Revelation 22:21", "1 Kings 1:1", "1 Samuel 1:1"],
              (try? k.passages("Йоан 3:16; 1 Кор. 13:4-7; Откр 22:21; 3 Царе 1:1; 1 Царе 1:1"))?.map(\.reference) ?? [])
        // Every book by each of its names, long and short, finds itself; none is taken for another.
        let wrong = BibleBooks.all.prefix(66).flatMap { b in ([b.english, b.bulgarian, b.code] + b.short + b.osis).filter { BibleBooks.code($0) != b.code }.map { "\($0)≠\(b.code)" } }
        check("books.names", wrong.isEmpty, wrong)
        check("books.kjv", k.books.indices.allSatisfy { k.bookIndex(k.books[$0].name) == $0 }, k.books.indices.filter { k.bookIndex(k.books[$0].name) != $0 })
        check("books.none", k.bookIndex("Нещо") == nil && k.bookIndex("X") == nil)

        guard let good else { return }
        let shelf = BibleShelf.shared, before = shelf.all.count
        if let b = try? shelf.add(good) {
            check("shelf.added", shelf.all.count == before + 1 && shelf.current === b && shelf.named("пр") === b)
            check("shelf.kept", b.file.map { FileManager.default.fileExists(atPath: $0.path) && $0.path.hasPrefix(Store.shared.root.path) } == true, b.file?.path ?? "nil")
            let p = b.presentation((try? b.passages("Йоан 3:1-4")) ?? [])
            check("shelf.slides", p.name == "Йоан 3 (ПР)" && p.groups.first?.slides.first?.elements.first?.text.hasSuffix("Йоан 3 ПР") == true, "\(p.name) | \(p.groups.first?.slides.first?.elements.first?.text ?? "")")
            check("shelf.tool", (try? BibleTools.run(["action": "lookup", "reference": "Йоан 1:1", "translation": "ПР"]).text) == "Йоан 1:1 (ПР)\n1 Стих 1 1 за Бога.")
            check("shelf.command", CommandParser.parse("bible Йоан 3:1").count == 1)
            _ = try? shelf.add(good); check("shelf.again", shelf.all.count == before + 1)
            shelf.remove(b); check("shelf.removed", shelf.all.count == before && shelf.current === Bible.kjv && b.file.map { !FileManager.default.fileExists(atPath: $0.path) } == true)
        } else { check("shelf.added", false) }
    }

    /// A slide's timer, from a ProPresenter file and on the clock.
    static func timers() {
        let store = Store.shared, live = Live.shared
        store.editShow { $0.timers.append(TimerDef(name: "Отброяване", duration: 300)) }
        guard let t = store.show.timers.last else { return check("timer.made", false) }
        live.perform(.startTimerFrom(t.id, 90))
        let left = live.timerValue(t.id)
        check("timer.from", left > 88 && left < 91 && live.timers[t.id]?.running == true, left)
        check("timer.length", store.show.timers.last?.duration == 90 && store.show.timers.last?.kind == .countdown)
        live.perform(.stopTimer(t.id)); live.perform(.resetTimer(t.id))
        check("timer.reset", abs(live.timerValue(t.id) - 90) < 1 && live.timers[t.id]?.running == false, live.timerValue(t.id))
        live.perform(.startTimerFrom(UUID(), 10)); check("timer.unknown", store.show.timers.count >= 1)

        // As in a ProPresenter file: {2 what, 4 {1 {1 id}, 2 name}, 10 {1 {1 seconds}}}.
        func field(_ n: Int, _ d: Data) -> Data { Data([UInt8(n << 3 | 2), UInt8(d.count)]) + d }
        func whole(_ n: Int, _ v: Int) -> Data { Data([UInt8(n << 3), UInt8(v)]) }
        func action(_ what: Int, _ id: UUID, _ name: String, _ seconds: Double?) -> [Action] {
            var d = whole(2, what) + field(4, field(1, field(1, Data(id.uuidString.utf8))) + field(2, Data(name.utf8)))
            if let seconds { d += field(10, field(1, Data([1 << 3 | 1]) + withUnsafeBytes(of: seconds.bitPattern.littleEndian) { Data($0) })) }
            return ProPresenterImport.timer(PBMessage(d))
        }
        let theirs = UUID()
        check("timer.import.from", action(3, theirs, "До началото", 600) == [.startTimerFrom(theirs, 600)], action(3, theirs, "До началото", 600))
        check("timer.import.made", store.show.timers.contains { $0.id == theirs && $0.name == "До началото" && $0.duration == 600 })
        let n = store.show.timers.count
        // Another Mac's timer of the same name is the one we have; the other words for it each do their part.
        check("timer.import.name", action(0, UUID(), "до НАЧАЛОТО", nil) == [.startTimer(theirs)] && store.show.timers.count == n)
        check("timer.import.stop", action(1, theirs, "", nil).isEmpty && action(1, theirs, "x", nil) == [.stopTimer(theirs)] && action(4, theirs, "x", nil) == [.stopTimer(theirs), .resetTimer(theirs)])
        // ProPresenter's color effects by their names there.
        check("effects.import", MediaEffect.named("Sepia Tone", 1) != nil && MediaEffect.named("Нещо", 1) == nil)
    }

    static func language() {
        let bg = L10n.table(for: "bg")
        check("bg.many", bg.count > 2600, bg.count)
        func fill(_ s: String, _ p: [String]) -> String { var x = L10n.Phrase(stringLiteral: ""); x.parts = p; return x.fill(s) }
        check("bg.one", fill("{1} {1:слайд|слайда} в {2}", ["1", "{1}"]) == "1 слайд в {1}")
        check("bg.many2", fill("{1} {1:слайд|слайда}", ["21"]) == "21 слайда")
        check("bg.context", L10n.t("Cut##menu") == "Cut", L10n.t("Cut##menu"))
        // Every place a translation asks for is there in the English.
        let bad = bg.filter { k, v in
            func places(_ s: String) -> Set<String> { Set(s.components(separatedBy: "{").dropFirst().map { String($0.prefix { $0.isNumber }) }.filter { !$0.isEmpty }) }
            return !places(v).isSubset(of: places(k))
        }.keys
        check("bg.places", bad.isEmpty, Array(bad.prefix(5)))
    }
}
#endif
