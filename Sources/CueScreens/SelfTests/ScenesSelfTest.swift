// Our addition (not in Churchfront Screens): the cue desk inside this app, against the desk's real server with throwaway data. Debug builds only.
#if DEBUG
import AppKit
import WebKit

/// CUESCREENS_SCENESTEST=<out.json> with CUESCREENS_SCENES=<address of a test server>. Silent; nothing reaches ProPresenter or a screen.
@MainActor
enum ScenesSelfTest {
    static var results: [String: Any] = [:]
    static func check(_ name: String, _ ok: Bool, _ note: Any? = nil) { results[name] = ok; if !ok, let note { results[name + " ?"] = "\(note)" } }
    static func wait(_ s: Double) async { try? await Task.sleep(nanoseconds: UInt64(s * 1e9)) }
    static func until(_ s: Double, _ f: () async -> Bool) async -> Bool { let end = Date().addingTimeInterval(s); while Date() < end { if await f() { return true }; await wait(0.2) }; return await f() }

    static func runIfAsked() {
        guard let out = ProcessInfo.processInfo.environment["CUESCREENS_SCENESTEST"] else { return }
        Task { @MainActor in
            await wait(1); await run(URL(fileURLWithPath: out))
            try? JSONSerialization.data(withJSONObject: results, options: [.prettyPrinted, .sortedKeys]).write(to: URL(fileURLWithPath: out))
            NSApp.terminate(nil)
        }
    }

    static func run(_ out: URL) async {
        let desk = ScenesDesk.shared, store = Store.shared, live = Live.shared
        func js(_ s: String) async -> Any? {
            guard let w = desk.web else { return nil }
            do { return try await w.callAsyncJavaScript(s, contentWorld: .page) } catch { return "грешка: \((error as NSError).userInfo["WKJavaScriptExceptionMessage"] ?? error)" }
        }
        // Another window of the desk is open: this one waits and says so. (The runner reports one before starting us.)
        UIState.shared.mode = .scenes
        desk.open()
        check("elsewhere", await until(5) { desk.place == .elsewhere }, desk.place)
        desk.open(evenIfElsewhere: true)
        check("opens", await until(6) { desk.place == .open }, "\(desk.place) \(desk.problem ?? "")")
        // In the app's own window, which a test copy keeps in the background.
        await wait(0.5)
        guard let win = desk.web?.window, let host = win.contentView else { return check("window", false) }
        check("page", await until(10) { (await js("return document.readyState + ' ' + (typeof pp)")) as? String == "complete function" }, await js("return document.readyState + ' ' + (typeof pp) + ' ' + location.href") ?? "nil")
        check("bridge", (await js("return window.__screensApp === true && TEST === false")) as? Bool == true)

        let version = await js("return (await pp('version')).host_description") as? String
        check("version", version == AppIdentity.latin, version ?? "nil")
        guard let song = store.presentations.first(where: { $0.kind == .song }) else { return check("song", false) }
        live.perform(.clearAll)
        _ = await js("await pp('v1/presentation/\(song.id.uuidString)/1/trigger'); return 1")
        check("slide", live.slide?.presentationID == song.id && live.slide?.index == 1, live.slide.map { "\($0)" } ?? "nil")
        let panel = await js("const s = await (await fetch('/api/screens')).json(); return JSON.stringify({ok: s.ok, on: s.on, screens: Array.isArray(s.screens) ? s.screens.length : -1, look: !!s.look, slide: !!s.slide, layers: !!s.layers})") as? String
        check("panel", panel?.contains("\"ok\":true") == true && panel?.contains("\"look\":true") == true && panel?.contains("\"slide\":true") == true && panel?.contains("\"layers\":true") == true && panel?.contains("\"screens\":-1") == false, panel ?? "nil")
        _ = await js("await pp('v1/clear/layer/slide'); return 1"); check("clear", live.slide == nil)
        // The desk's own commands, as its steps give them.
        let said = await js("if (typeof ppCommand !== 'function') return 'няма ppCommand'; if (!show) return 'няма проект'; show.settings.pp.enabled = true; await ppCommand({action: 'slide', pres: '\(song.id.uuidString)', index: 0}); return 'добре'") as? String
        check("command", said == "добре" && live.slide?.index == 0, said ?? "nil")
        _ = await js("await ppCommand({action: 'clearAll'}); return 1"); check("command.clear", live.slide == nil)
        check("wrong", (await js("try { await pp('v1/presentation/няма/0/trigger'); return 'мина' } catch (e) { return 'отказ' }")) as? String == "отказ")
        // The app's sound switch holds for the desk (nothing is heard here either way: a test copy is shut after it).
        let was = AudioDeck.shared.mainMuted; AudioDeck.shared.mainMuted = false
        _ = await js("const c = new AudioContext(), o = new OscillatorNode(c); o.connect(c.destination); window.__c = c; return 1"); await wait(0.2)
        check("sound.on", (await js("return JSON.stringify(window.__screensGains())")) as? String == "[1]", await js("return JSON.stringify(window.__screensGains())") ?? "nil")
        AudioDeck.shared.mainMuted = true; await wait(0.3)
        check("sound.off", (await js("return JSON.stringify(window.__screensGains())")) as? String == "[0]")
        AudioDeck.shared.mainMuted = was; _ = await js("await window.__c.close(); return 1")
        // Its own server still answers the rest.
        check("server", (await js("return (await (await fetch('/api/version')).json()).fresh")) as? Bool != nil)
        // Keys belong to the desk while it is in front.
        let space = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: win.windowNumber, context: nil, characters: " ", charactersIgnoringModifiers: " ", isARepeat: false, keyCode: 49)
        check("keys", space.map { !KeyControl.shared.handle($0) } == true && live.slide == nil)
        // The page goes on while another mode is on top, and comes back as it was.
        _ = await js("window.__beats = 0; setInterval(() => window.__beats++, 100); return 1"); await wait(2)
        let front = await js("const n = window.__beats; window.__beats = 0; return n") as? Int ?? 0
        check("front", front > 14, front)
        UIState.shared.mode = .program; await wait(3)
        let beats = await js("return window.__beats") as? Int ?? 0
        check("behind", beats > 22 && desk.web?.window != nil && desk.web?.window !== win, beats)
        UIState.shared.mode = .scenes; await wait(1)
        check("back", desk.web?.superview != nil && desk.web?.window === win, desk.web?.window ?? "nil")
        check("prompter", (await js("openPrompter(); await new Promise(r => setTimeout(r, 1500)); return 1")) as? Int == 1 && NSApp.windows.contains { $0.title == L10n.t("Prompter") }, NSApp.windows.map(\.title))
        check("no.outside", ScenesDesk.answer(method: "GET", target: "/api/show", body: nil).status == 404)
        if let w = desk.web {
            let i = try? await w.takeSnapshot(configuration: nil)
            if let t = i?.tiffRepresentation { try? NSBitmapImageRep(data: t)?.representation(using: .png, properties: [:])?.write(to: out.deletingLastPathComponent().appendingPathComponent("сценки-страница.png")) }
        }
        if let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) { host.cacheDisplay(in: host.bounds, to: rep); try? rep.representation(using: .png, properties: [:])?.write(to: out.deletingLastPathComponent().appendingPathComponent("сценки-прозорец.png")) }
        // Its address may only be on this Mac.
        let addr = desk.address; desk.address = "example.com:80"; check("address", desk.url == nil); desk.address = addr
        desk.close(); check("closed", desk.place == .unopened && desk.web == nil)
    }
}
#endif
