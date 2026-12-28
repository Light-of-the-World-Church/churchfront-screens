// Our addition (not in Churchfront Screens): a long, silent service on every screen at once, with nothing leaving this Mac. Debug builds only.
#if DEBUG
import AppKit
import Darwin
import SyphonBridge

/// CUESCREENS_SERVICETEST=<out.json> on a copy of a real library, CUESCREENS_SERVICEMINUTES=<minutes>. Every screen goes out by Syphon at its
/// own size with a program taking it, as the wall, the stream, the stage and the foyer would run together. Songs, sermons, scripture, videos,
/// messages, timers and looks at an operator's pace; what is live is checked after every step. Written out every minute.
@MainActor
enum ServiceSelfTest {
    static func runIfAsked() {
        let env = ProcessInfo.processInfo.environment
        guard let out = env["CUESCREENS_SERVICETEST"] else { return }
        Task { @MainActor in await run(URL(fileURLWithPath: out), minutes: Double(env["CUESCREENS_SERVICEMINUTES"] ?? "") ?? 1) }
    }

    private static var memory: Int {
        var i = task_vm_info_data_t(), n = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
        let ok = withUnsafeMutablePointer(to: &i) { $0.withMemoryRebound(to: integer_t.self, capacity: Int(n)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &n) } }
        return ok == KERN_SUCCESS ? Int(i.phys_footprint / 1_048_576) : 0
    }
    private static var cpu: Double { var r = rusage(); getrusage(RUSAGE_SELF, &r); return Double(r.ru_utime.tv_sec + r.ru_stime.tv_sec) + Double(r.ru_utime.tv_usec + r.ru_stime.tv_usec) / 1e6 }

    static func run(_ out: URL, minutes: Double) async {
        func wait(_ s: Double) async { try? await Task.sleep(nanoseconds: UInt64(max(0, s) * 1e9)) }
        await wait(2)
        let store = Store.shared, live = Live.shared
        var wrong: [String] = [], counts: [String: Int] = [:], mem: [Int] = [], seed: UInt64 = 7
        func pick(_ n: Int) -> Int { seed = seed &* 6364136223846793005 &+ 1442695040888963407; return n < 1 ? 0 : Int((seed >> 33) % UInt64(n)) }
        let pulse = JumpSelfTest.Pulse()
        var last = "", stalls: [String] = []                   // what the operator's side was doing when it stood still over 0.2 s
        func did(_ k: String, _ name: String = "") {
            counts[k, default: 0] += 1
            let l = pulse.take(); if l > 0.2, stalls.count < 80 { stalls.append("\(Int(l * 1000)) ms · \(last)") }
            last = name.isEmpty ? k : k + " · " + name
        }
        func expect(_ ok: Bool, _ what: @autoclosure () -> String) { if !ok, wrong.count < 60 { wrong.append(what()) } }

        // Every screen by Syphon, each with a taker.
        let tag = " проба \(getpid())"
        store.editShow { s in for i in s.screens.indices { s.screens[i].output = .syphon(name: s.screens[i].name + tag, alpha: false); s.screens[i].enabled = true } }
        SyphonOutputs.shared.sync(screens: store.show.screens)
        await wait(1)
        var takers: [UUID: UnsafeMutableRawPointer] = [:]
        for s in store.show.screens { for _ in 0..<30 where takers[s.id] == nil { takers[s.id] = syphon_find(s.name + tag); if takers[s.id] == nil { await wait(0.1) } } }
        expect(takers.count == store.show.screens.count, "вижда се от \(takers.count) от \(store.show.screens.count) екрана")

        // The foyer goes round on its own the whole time.
        var news = Presentation(name: "Новини – проба", kind: .announcement, groups: [SlideGroup(name: "Новини", color: RGBA(r: 0.2, g: 0.4, b: 0.8), slides: (1...4).map { .text("Новина \($0)") })])
        for i in news.groups[0].slides.indices { news.groups[0].slides[i].autoAdvance = 4 }
        news.loops = true; store.update(news)
        live.trigger(.init(presentationID: news.id, index: 0))
        if let t = store.show.timers.first { live.perform(.startTimer(t.id)) }

        let began = Date(), cpu0 = cpu
        func report(_ done: Bool, _ paces: [UUID: FrameCompositor.Pace]) {
            var r: [String: Any] = ["done": done, "minutes": (Date().timeIntervalSince(began) / 6).rounded() / 10, "wrong": wrong, "counts": counts, "memoryMB": mem, "cpuSeconds": Int(cpu - cpu0),
                                    "longestStallMs": Int(pulse.longest * 1000), "stalls": stalls]
            var screens: [String: Any] = [:]
            for s in store.show.screens { screens["\(s.name) \(s.width)×\(s.height)"] = paces[s.id]?.report ?? [:] }
            r["screens"] = screens
            try? JSONSerialization.data(withJSONObject: r, options: [.prettyPrinted, .sortedKeys]).write(to: out)
        }
        pulse.start(givingUpAfter: 25) { try? Data(#"{"done": false, "froze": true}"#.utf8).write(to: out); exit(3) }
        await wait(2)
        pulse.reset()
        let paces = SyphonOutputs.shared.measure()

        // CUESCREENS_SERVICEPICTURES=<n>: n different pictures and clips one after another, for what they leave in memory.
        if let n = ProcessInfo.processInfo.environment["CUESCREENS_SERVICEPICTURES"].flatMap(Int.init) {
            let all = store.show.media.filter { ($0.kind == .image || $0.kind == .video) && FileManager.default.fileExists(atPath: $0.path) }
            let some = stride(from: 0, to: all.count, by: max(1, all.count / max(n, 1))).map { all[$0] }.prefix(n)
            for (k, m) in some.enumerated() {
                live.perform(.playMedia(m)); await wait(0.5); did(m.kind == .image ? "картини" : "видео", m.name)
                autoreleasepool { _ = StagePicture.image(m)?.cgImage(forProposedRect: nil, context: nil, hints: nil); _ = MediaLibrary.shared.thumb(m); _ = MediaLibrary.shared.still(m) }
                expect(live.media?.id == m.id, "не се показа \(m.path)")
                if k % 10 == 9 { mem.append(memory); report(false, paces) }
            }
            live.perform(.clearAll); await wait(8); mem.append(memory); report(true, paces); pulse.stop()
            takers.values.forEach { syphon_let_go($0) }; SyphonOutputs.shared.closeAll(); NSApp.terminate(nil); return
        }

        let lists = store.show.playlists.filter { $0.items.count > 2 }.suffix(25)
        let videos = store.show.media.filter { $0.kind == .video && FileManager.default.fileExists(atPath: $0.path) }
        let pictures = store.show.media.filter { $0.kind == .image && FileManager.default.fileExists(atPath: $0.path) }
        let looks = store.show.looks, first: UUID? = store.show.lookID
        let end = began.addingTimeInterval(minutes * 60)
        var lastNews = -1, newsAt = Date(), written = Date()
        func watchNews() {
            let i = live.announcement?.index ?? -1
            if i != lastNews { lastNews = i; newsAt = Date() }
            expect(live.announcement?.presentationID == news.id, "новините във фоайето спряха")
            expect(Date().timeIntervalSince(newsAt) < 9, "новините стоят \(Int(Date().timeIntervalSince(newsAt))) s на едно място"); if Date().timeIntervalSince(newsAt) >= 9 { newsAt = Date() }
        }
        outer: while Date() < end {
            for list in lists.shuffledBy(pick) {
                for (n, item) in list.items.enumerated() {
                    guard Date() < end else { break outer }
                    guard case .presentation(let id) = item.kind, let p = store.presentation(id), p.kind != .announcement else { continue }
                    if !videos.isEmpty, pick(3) == 0 { let m = videos[pick(videos.count)]; live.perform(.playMedia(m)); did("видео", m.name); await wait(0.6); expect(live.media != nil, "видеото не тръгна") }
                    else if !pictures.isEmpty, pick(4) == 0 { let m = pictures[pick(pictures.count)]; live.perform(.playMedia(m)); did("картини", m.name); await wait(0.4) }
                    let slides = p.ordered().count
                    live.perform(.triggerPlaylistItem(playlist: list.id, item: n, slide: 0)); did("презентации", p.name); await wait(0.5)
                    if slides > 0 { expect(live.slide?.presentationID == id, "не се пусна \(p.name)") }
                    for k in 1..<max(2, min(slides, 9)) where k < slides {
                        // Mostly the next slide, now and then a jump (back to the chorus) or a hurried double press.
                        if pick(6) == 0 { let to = pick(slides); live.trigger(.init(presentationID: id, index: to, playlistID: list.id, itemIndex: n)); await wait(0.1); expect(live.slide?.index == to, "\(p.name): скок към \(to), а е \(live.slide?.index ?? -1)") }
                        else { let was = live.slide?.index ?? -1; live.perform(.next); await wait(0.05); if was + 1 < slides { expect(live.slide?.index == was + 1, "\(p.name): след \(was) е \(live.slide?.index ?? -1)") } }
                        did("слайдове", "\(p.name) \(live.slide?.index ?? -1)"); await wait(pick(8) == 0 ? 0.15 : 1.2 + Double(pick(20)) / 10); watchNews()
                    }
                    switch pick(7) {
                    case 0: live.perform(.clearAll); did("изчисти всичко"); await wait(1); expect(live.slide == nil && live.media == nil, "изчистването остави нещо")
                    case 1: if looks.count > 1 { live.perform(.setLook(looks[pick(looks.count)].id)); did("изгледи"); await wait(2); if let first { live.perform(.setLook(first)) } }
                    case 2: live.perform(.stageMessage("Проба \(n)")); did("съобщения"); await wait(1.5); live.perform(.hideStageMessage)
                    case 3:
                        let b = BibleShelf.shared.current
                        if let pas = try? b.passages("John 3:16-18").first, let s = b.slides(for: pas).first {
                            let v = Presentation(name: "Стих", kind: .scripture, groups: [SlideGroup(name: "Стих", color: RGBA(r: 0.2, g: 0.4, b: 0.8), slides: [.text(s.text)])])
                            store.update(v); live.trigger(.init(presentationID: v.id, index: 0)); did("стихове"); await wait(2); expect(live.slide?.presentationID == v.id, "стихът не се показа")
                        }
                    case 4: if let t = store.show.timers.first { live.perform(.resetTimer(t.id)); live.perform(.startTimer(t.id)); did("таймер") }
                    case 5: live.perform(.clear(.slide)); did("изчисти слайда"); await wait(0.6); expect(live.slide == nil, "слайдът остана")
                    default: break
                    }
                    if Date().timeIntervalSince(written) > 30 { written = Date(); mem.append(memory); report(false, paces) }
                }
            }
        }
        // The wall's picture is there for its taker at the very end.
        if let c = lists.last?.items.lazy.compactMap({ i -> UUID? in if case .presentation(let id) = i.kind { return id } else { return nil } }).first {
            live.perform(.clearAll); await wait(1.5); live.trigger(.init(presentationID: c, index: 0)); await wait(1.5)
            for s in store.show.screens {
                guard let t = takers[s.id], let pic = syphon_newest(t) else { expect(false, "\(s.name): няма картина"); continue }
                expect(IOSurfaceGetWidth(pic) == s.width && IOSurfaceGetHeight(pic) == s.height, "\(s.name): размер \(IOSurfaceGetWidth(pic))×\(IOSurfaceGetHeight(pic))")
                IOSurfaceLock(pic, .readOnly, nil)
                let base = IOSurfaceGetBaseAddress(pic).assumingMemoryBound(to: UInt8.self), row = IOSurfaceGetBytesPerRow(pic)
                var lit = 0; for y in stride(from: 0, to: s.height, by: 6) { for x in stride(from: 0, to: s.width, by: 6) where base[y * row + x * 4 + 1] > 60 { lit += 1 } }
                IOSurfaceUnlock(pic, .readOnly, nil)
                expect(lit > 20, "\(s.name): картината е празна")
            }
        }
        mem.append(memory); report(true, paces); pulse.stop()
        takers.values.forEach { syphon_let_go($0) }
        SyphonOutputs.shared.closeAll()
        NSApp.terminate(nil)
    }
}

private extension Collection {
    /// The same order every time, so two runs can be compared.
    func shuffledBy(_ pick: (Int) -> Int) -> [Element] { var a = Array(self); for i in stride(from: a.count - 1, to: 0, by: -1) { a.swapAt(i, pick(i + 1)) }; return a }
}
#endif
