// Our addition (not in Churchfront Screens): Plays, the cue desk for stage plays (Stage Play Console), as a mode of this app. The desk itself is
// unchanged: its own page, from its own small server on this Mac. Only what it would send to ProPresenter is answered here instead,
// inside the app, so its pictures, videos and words go to these screens.
import AppKit
import Observation
import SwiftUI
import WebKit

@MainActor @Observable
final class ScenesDesk: NSObject {
    static let shared = ScenesDesk()

    enum Place: Equatable { case unopened, asking, open, absent, elsewhere }
    private(set) var place: Place = .unopened
    private(set) var problem: String?
    @ObservationIgnored private(set) var web: WKWebView?
    @ObservationIgnored private var windows: [ObjectIdentifier: NSWindow] = [:]
    @ObservationIgnored private var server: Process?
    @ObservationIgnored private var own = Set<String>()

    private static let silent = ProcessInfo.processInfo.environment["CUESCREENS_SILENT"] != nil
    private static let env = ProcessInfo.processInfo.environment["CUESCREENS_SCENES"]     // tests: another address
    private static let testing = ProcessInfo.processInfo.environment.keys.contains { $0.hasPrefix("CUESCREENS_") && $0.hasSuffix("TEST") }

    static let standardAddress = "127.0.0.1:8765"
    /// A test copy only ever asks the address it was given, never the desk somebody may be running a play from.
    var address: String = env ?? (testing ? "127.0.0.1:9" : UserDefaults.standard.string(forKey: "scenesAddress") ?? standardAddress) {
        didSet { UserDefaults.standard.set(address, forKey: "scenesAddress") }
    }
    /// The mode shows where the desk has been used, or once it is turned on in Settings.
    var enabled: Bool = env != nil || (!testing && (UserDefaults.standard.object(forKey: "scenesMode") as? Bool
        ?? ["Stage Play Console", "Пулт за сценки"].contains { FileManager.default.fileExists(atPath: NSHomeDirectory() + "/Documents/\($0)/Проекти") })) {   // its projects: the folder's name now, and before
        didSet {
            UserDefaults.standard.set(enabled, forKey: "scenesMode")
            if !enabled, UIState.shared.mode == .scenes { UIState.shared.mode = .program }
        }
    }

    var url: URL? {
        let a = address.trimmingCharacters(in: .whitespaces)
        guard let u = URL(string: a.contains("://") ? a : "http://" + a), let h = u.host, ["127.0.0.1", "localhost"].contains(h) else { return nil }   // this Mac only
        return u
    }

    // MARK: Opening

    /// Asks the server whether it is there and whether the desk is open in another window, then opens the page.
    func open(evenIfElsewhere: Bool = false) {
        guard let url else { place = .absent; problem = L10n.t("The desk's address must be on this Mac, like 127.0.0.1:8765."); return }
        guard place != .asking else { return }
        place = .asking; problem = nil
        Task {
            var r = URLRequest(url: url.appendingPathComponent("api/version")); r.timeoutInterval = 3
            guard let (d, _) = try? await URLSession.shared.data(for: r), let v = try? JSONSerialization.jsonObject(with: d) as? [String: Any] else {
                place = .absent; return
            }
            if let f = v["folder"] as? String, !Self.testing { UserDefaults.standard.set(f, forKey: "scenesFolder") }
            // Two open desks would each run the play. The desk tells its server every few seconds that it is open.
            if !evenIfElsewhere, let (s, _) = try? await URLSession.shared.data(from: url.appendingPathComponent("api/status")),
               let all = try? JSONSerialization.jsonObject(with: s) as? [String: [String: Any]],
               all.contains(where: { !own.contains($0.key) && ($0.value["_seen"] as? Double ?? 0) > Date().timeIntervalSince1970 - 12 }) {
                place = .elsewhere; return
            }
            show(url)
        }
    }

    private func show(_ url: URL) {
        if web == nil {
            let c = WKWebViewConfiguration()
            c.mediaTypesRequiringUserActionForPlayback = []
            c.preferences.inactiveSchedulingPolicy = .none       // the play goes on while another mode is on top
            c.userContentController.addUserScript(WKUserScript(source: Self.script(silent: Self.silent), injectionTime: .atDocumentStart, forMainFrameOnly: true))
            c.userContentController.addScriptMessageHandler(ScenesBridge(), contentWorld: .page, name: "screens")
            let w = WKWebView(frame: CGRect(x: 0, y: 0, width: 1200, height: 800), configuration: c)
            w.stayAwake()
            w.uiDelegate = self; w.navigationDelegate = self
            web = w
        }
        web?.load(URLRequest(url: url))
        place = .open
    }

    /// The app's sound switch, told to the page.
    func applySound() { web?.evaluateJavaScript("window.__screensMute && window.__screensMute(\(AudioDeck.shared.mainMuted))") { _, _ in } }

    func reload() { place == .open ? _ = web?.reload() : open() }

    /// Lets go of the page, so the desk can be used in its own window.
    func close() {
        learnOwn()
        web?.load(URLRequest(url: URL(string: "about:blank")!)); web = nil; place = .unopened
        windows.values.forEach { $0.close() }; windows = [:]
    }

    // MARK: The desk's own server

    /// The folder the desk's program is in, from the last time it answered.
    var folder: String? {
        UserDefaults.standard.string(forKey: "scenesFolder").flatMap { FileManager.default.fileExists(atPath: $0 + "/server.py") ? $0 : nil }
    }

    /// Starts the desk's server, without a window of its own. Only a server started here is ever stopped here.
    func startServer() {
        guard let folder, server?.isRunning != true else { return }
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/python3"); p.arguments = [folder + "/server.py"]
        p.currentDirectoryURL = URL(fileURLWithPath: folder)
        p.standardOutput = FileHandle.nullDevice; p.standardError = FileHandle.nullDevice
        do { try p.run() } catch { problem = L10n.t("The desk's server didn't start: \(error.localizedDescription)"); return }
        server = p; place = .asking
        Task {
            for _ in 0..<20 {
                try? await Task.sleep(nanoseconds: 300_000_000)
                if let url, let (_, r) = try? await URLSession.shared.data(from: url.appendingPathComponent("api/version")), (r as? HTTPURLResponse)?.statusCode == 200 { place = .unopened; open(); return }
                if !p.isRunning { break }
            }
            place = .absent; problem = L10n.t("The desk's server didn't start: \(p.isRunning ? L10n.t("it doesn't answer") : L10n.t("it stopped at once"))")
        }
    }
    func quit() { if server?.isRunning == true { server?.terminate() } }

    // MARK: What the page asks of ProPresenter

    /// Answered by the same code as the network API, without a network in between.
    static func answer(method: String, target: String, body: String?) -> HTTPResponse {
        var c = URLComponents(string: target) ?? URLComponents()
        var path = c.path; if !path.hasPrefix("/") { path = "/" + path }
        while path.count > 1 && path.hasSuffix("/") { path.removeLast() }
        c.path = path
        let q = Dictionary((c.queryItems ?? []).map { ($0.name, $0.value ?? "") }, uniquingKeysWith: { a, _ in a })
        guard PresentationAPI.handles(path) else { return .error(404, "not found") }
        return PresentationAPI.respond(HTTPRequest(method: method, path: path, query: q, headers: ["content-type": "application/json"], body: Data((body ?? "").utf8), peer: "127.0.0.1"), path: path)
    }

    /// The page's fetch, with /pp/… and the screens panel's question answered by the app. Everything else goes to the desk's server as before.
    static func script(silent: Bool) -> String {
        #"""
        (() => {
          const real = window.fetch.bind(window);
          const ask = async (method, path, body) => {
            const a = await webkit.messageHandlers.screens.postMessage({ method, path, body: body == null ? null : String(body) });
            const bin = atob(a.body), bytes = new Uint8Array(bin.length);
            for (let i = 0; i < bin.length; i++) bytes[i] = bin.charCodeAt(i);
            return new Response(a.status === 204 ? null : bytes, { status: a.status, headers: { 'Content-Type': a.type } });
          };
          const PANEL = { screens: 'v1/status/screens', on: 'v1/status/audience_screens', look: 'v1/look/current', layers: 'v1/status/layers',
            stage: 'v1/stage/layout_map', slide: 'v1/status/slide', item: 'v1/media/playlist/active',
            video: 'v1/transport/presentation/current', time: 'v1/transport/presentation/time' };
          window.fetch = async (what, opts) => {
            const u = new URL(typeof what === 'string' ? what : what.url || String(what), location.href);
            const method = ((opts && opts.method) || (what && what.method) || 'GET').toUpperCase();
            if (u.origin !== location.origin) return real(what, opts);
            if (u.pathname.startsWith('/pp/')) return ask(method, u.pathname.slice(3) + u.search, opts && opts.body);
            if (u.pathname === '/api/screens') {
              const out = { ok: true };
              await Promise.all(Object.entries(PANEL).map(async ([k, p]) => { try { const r = await ask('GET', '/' + p); out[k] = r.ok ? await r.json() : null; } catch { out[k] = null; } }));
              return new Response(JSON.stringify(out), { status: 200, headers: { 'Content-Type': 'application/json' } });
            }
            return real(what, opts);
          };
          window.__screensApp = true;
          // The app's own sound switch holds for the desk too: everything the desk plays passes one more gain on its way out.
          const gates = new Map(), join = AudioNode.prototype.connect; let off = false;
          AudioNode.prototype.connect = function (to, ...rest) {
            if (!(to instanceof AudioDestinationNode) || to.context instanceof OfflineAudioContext) return join.call(this, to, ...rest);
            let g = gates.get(to.context);
            if (!g) { g = new GainNode(to.context, { gain: off ? 0 : 1 }); join.call(g, to); gates.set(to.context, g); }
            join.call(this, g, ...rest); return to;
          };
          window.__screensMute = v => { off = v; for (const g of gates.values()) g.gain.value = v ? 0 : 1; };
          window.__screensGains = () => [...gates.values()].map(g => g.gain.value);
        })();
        """# + (silent ? #"""
        (() => {   // a test copy never makes a sound
          const join = AudioNode.prototype.connect;
          AudioNode.prototype.connect = function (to, ...rest) {
            if (!(to instanceof AudioDestinationNode)) return join.call(this, to, ...rest);
            const shut = new GainNode(to.context, { gain: 0 }); join.call(this, shut); join.call(shut, to); return to;     // after the switch's own gain, whatever that is
          };
          const play = HTMLMediaElement.prototype.play;
          HTMLMediaElement.prototype.play = function () { this.muted = true; return play.call(this); };
        })();
        """# : "")
    }

    /// The desk gives itself an id when it reports; remembering it keeps this window from being taken for another one.
    fileprivate func learnOwn() {
        web?.evaluateJavaScript("typeof CLIENT_ID !== 'undefined' ? String(CLIENT_ID) : ''") { [weak self] v, _ in if let s = v as? String, !s.isEmpty { self?.own.insert(s) } }
    }
}

private final class ScenesBridge: NSObject, WKScriptMessageHandlerWithReply {
    func userContentController(_ c: WKUserContentController, didReceive m: WKScriptMessage) async -> (Any?, String?) {
        // Only the desk's own page: a page it might open from elsewhere has no say over the screens.
        guard m.frameInfo.isMainFrame, m.frameInfo.securityOrigin.host == ScenesDesk.shared.url?.host, m.frameInfo.securityOrigin.port == ScenesDesk.shared.url?.port ?? 80,
              let d = m.body as? [String: Any], let path = d["path"] as? String else { return (nil, "refused") }
        let r = ScenesDesk.answer(method: d["method"] as? String ?? "GET", target: path, body: d["body"] as? String)
        return (["status": r.status, "type": r.contentType, "body": r.body.base64EncodedString()], nil)
    }
}

extension ScenesDesk: WKUIDelegate, WKNavigationDelegate {
    /// The desk's prompter opens a window of its own, on the same connection, so it follows the play.
    func webView(_ w: WKWebView, createWebViewWith c: WKWebViewConfiguration, for a: WKNavigationAction, windowFeatures f: WKWindowFeatures) -> WKWebView? {
        guard let u = a.request.url, u.host == url?.host, u.port == url?.port else {
            if let u = a.request.url, ["http", "https"].contains(u.scheme) { NSWorkspace.shared.open(u) }
            return nil
        }
        c.preferences.inactiveSchedulingPolicy = .none
        let v = WKWebView(frame: CGRect(x: 0, y: 0, width: f.width?.doubleValue ?? 1280, height: f.height?.doubleValue ?? 720), configuration: c)
        v.uiDelegate = self; v.navigationDelegate = self
        let win = NSWindow(contentRect: v.frame, styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        win.title = L10n.t("Prompter"); win.isReleasedWhenClosed = false; win.contentView = v; win.collectionBehavior = [.fullScreenPrimary]
        win.center(); if !Self.testing { win.makeKeyAndOrderFront(nil) }
        windows[ObjectIdentifier(v)] = win
        return v
    }
    func webViewDidClose(_ w: WKWebView) { windows.removeValue(forKey: ObjectIdentifier(w))?.close() }

    func webView(_ w: WKWebView, runJavaScriptAlertPanelWithMessage m: String, initiatedByFrame f: WKFrameInfo) async { _ = box(m, cancel: false) }
    func webView(_ w: WKWebView, runJavaScriptConfirmPanelWithMessage m: String, initiatedByFrame f: WKFrameInfo) async -> Bool { box(m, cancel: true) }
    func webView(_ w: WKWebView, runJavaScriptTextInputPanelWithPrompt p: String, defaultText d: String?, initiatedByFrame f: WKFrameInfo) async -> String? { askForName(L10n.t("Plays"), p, d ?? "") }
    private func box(_ m: String, cancel: Bool) -> Bool {
        let a = NSAlert(); a.messageText = m; a.addButton(withTitle: L10n.t("OK")); if cancel { a.addButton(withTitle: L10n.t("Cancel")) }
        return a.runModal() == .alertFirstButtonReturn
    }

    /// The desk's "choose a file" boxes.
    func webView(_ w: WKWebView, runOpenPanelWith p: WKOpenPanelParameters, initiatedByFrame f: WKFrameInfo) async -> [URL]? {
        let o = NSOpenPanel(); o.allowsMultipleSelection = p.allowsMultipleSelection; o.canChooseDirectories = p.allowsDirectories; o.canChooseFiles = true
        return o.runModal() == .OK ? o.urls : nil
    }

    func webView(_ w: WKWebView, decidePolicyFor a: WKNavigationAction) async -> WKNavigationActionPolicy {
        guard let u = a.request.url, a.targetFrame?.isMainFrame != false else { return .allow }
        if u.scheme == "about" || (u.host == url?.host && u.port == url?.port) { return .allow }
        NSWorkspace.shared.open(u)          // anything else belongs in the browser
        return .cancel
    }
    func webView(_ w: WKWebView, didFinish n: WKNavigation!) { if w === web { learnOwn(); applySound() } }
    func webView(_ w: WKWebView, didFailProvisionalNavigation n: WKNavigation!, withError e: Error) { if w === web { place = .absent; problem = NetWords.of(e) } }
    /// The page's process went away (out of memory, say): bring the desk back where its server has it.
    func webViewWebContentProcessDidTerminate(_ w: WKWebView) { w.reload() }
    func webView(_ w: WKWebView, requestMediaCapturePermissionFor o: WKSecurityOrigin, initiatedByFrame f: WKFrameInfo, type: WKMediaCaptureType) async -> WKPermissionDecision {
        o.host == url?.host ? .grant : .deny     // Safari's engine names the sound outputs only to a page that may listen
    }
}

/// The desk under a slim bar that says where it runs and what it drives.
struct ScenesWorkspace: View {
    var desk = ScenesDesk.shared
    @State private var settings = false

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Image(systemName: "theatermasks").foregroundStyle(Signal.accent)
                Text(L10n.t("Plays##mode").uppercased()).font(Signal.sans(11, .bold)).tracking(1.2)
                Text(desk.place == .open ? L10n.t("Pictures, videos and words from the desk go to these screens, not to ProPresenter. Sound goes to the Mac's own output.") : "")
                    .font(Signal.sans(11)).foregroundStyle(Signal.inkSubtle).lineLimit(1).truncationMode(.tail)
                Spacer()
                if desk.place == .open {
                    Button(L10n.t("Close the desk")) { desk.close() }.help(L10n.t("Lets the desk go here, so you can open it in its own app"))
                    Button { desk.reload() } label: { Image(systemName: "arrow.clockwise") }.help(L10n.t("Load the desk again"))
                }
                Button { settings.toggle() } label: { Image(systemName: "gearshape") }.help(L10n.t("The desk's address"))
                    .popover(isPresented: $settings, arrowEdge: .bottom) { ScenesSettings().padding(16).frame(width: 380) }
            }
            .buttonStyle(.borderless).controlSize(.small)
            .padding(.horizontal, 14).frame(height: 32).background(Signal.surfaceHeader)
            Hairline()
            if desk.place == .open, let w = desk.web { ScenesPage(web: w) } else { door }
        }
        .onAppear { if desk.place == .unopened { desk.open() } }
    }

    @ViewBuilder private var door: some View {
        VStack(spacing: 14) {
            Image(systemName: "theatermasks").font(.system(size: 40)).foregroundStyle(Signal.accent)
            switch desk.place {
            case .asking, .open:
                ProgressView().controlSize(.small)
                Text(L10n.t("Opening the desk...")).font(Signal.sans(14))
            case .elsewhere:
                Text(L10n.t("The desk is already open in another window")).font(Signal.sans(17, .semibold))
                Text(L10n.t("Two open desks would each run the play. Close the other one, then open it here.")).font(Signal.bodySm).foregroundStyle(Signal.inkMuted)
                HStack { Button(L10n.t("Check again")) { desk.open() }.keyboardShortcut(.defaultAction); Button(L10n.t("Open here anyway")) { desk.open(evenIfElsewhere: true) } }
            case .unopened:
                Text(L10n.t("The desk is closed here")).font(Signal.sans(17, .semibold))
                Button(L10n.t("Open the desk")) { desk.open() }.keyboardShortcut(.defaultAction)
            case .absent:
                Text(L10n.t("The desk isn't running")).font(Signal.sans(17, .semibold))
                Text(L10n.t("Its server doesn't answer at \(desk.address).")).font(Signal.bodySm).foregroundStyle(Signal.inkMuted)
                HStack {
                    if desk.folder != nil { Button(L10n.t("Start the desk")) { desk.startServer() }.keyboardShortcut(.defaultAction) }
                    Button(L10n.t("Check again")) { desk.open() }
                }
            }
            if let p = desk.problem { Text(p).font(Signal.bodySm).foregroundStyle(Signal.warning) }
        }
        .multilineTextAlignment(.center).padding(40).frame(maxWidth: .infinity, maxHeight: .infinity).background(Signal.bg)
    }
}

struct ScenesSettings: View {
    @Bindable var desk = ScenesDesk.shared
    @State private var address = ScenesDesk.shared.address
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Toggle(L10n.t("Show the Plays mode"), isOn: $desk.enabled)
            HStack {
                Text(L10n.t("The desk's address")).foregroundStyle(Signal.inkMuted)
                TextField(ScenesDesk.standardAddress, text: $address).labelsHidden().textFieldStyle(.roundedBorder).font(Signal.mono(12))
                    .onSubmit { desk.address = address.isEmpty ? ScenesDesk.standardAddress : address; desk.close(); desk.open() }
            }
            Text(L10n.t("The cue desk for plays: its steps, sounds and prompter, in this window. It is the same desk with the same projects."))
                .font(Signal.bodySm).foregroundStyle(Signal.inkMuted).fixedSize(horizontal: false, vertical: true)
        }
        .font(Signal.bodySm)
    }
}

/// WebKit slows a page down as soon as its window is covered or it has none: the desk's steps would come late while the operator is in
/// another mode or another app. These two switches of its own turn that off; where a later macOS drops them, the hidden window below still helps.
extension WKWebView {
    func stayAwake() {
        func off(_ o: NSObject, _ key: String) { if o.responds(to: NSSelectorFromString("_set" + key + ":")) { o.setValue(false, forKey: key.prefix(1).lowercased() + key.dropFirst()) } }
        off(self, "WindowOcclusionDetectionEnabled")
        off(configuration.preferences, "HiddenPageDOMTimerThrottlingEnabled")
        off(configuration.preferences, "PageVisibilityBasedProcessSuppressionEnabled")
    }
}

/// The one web view, moved into whichever window shows it.
struct ScenesPage: NSViewRepresentable {
    var web: WKWebView
    /// Where the page waits while another mode is on top: a window far off every screen.
    private static let waiting: NSWindow = {
        let w = NSWindow(contentRect: CGRect(x: -30_000, y: -30_000, width: 1200, height: 800), styleMask: .borderless, backing: .buffered, defer: false)
        w.isReleasedWhenClosed = false; w.isExcludedFromWindowsMenu = true; w.ignoresMouseEvents = true; w.collectionBehavior = [.transient, .ignoresCycle]
        return w
    }()
    static func dismantleNSView(_ v: NSView, coordinator: ()) {
        guard let web = v.subviews.first as? WKWebView, web === ScenesDesk.shared.web else { return }
        waiting.setContentSize(v.bounds.size == .zero ? CGSize(width: 1200, height: 800) : v.bounds.size)
        web.removeFromSuperview(); web.frame = waiting.contentView!.bounds; waiting.contentView!.addSubview(web); waiting.orderBack(nil)
    }
    func makeNSView(context: Context) -> NSView { let v = NSView(); hold(v); return v }
    func updateNSView(_ v: NSView, context: Context) { hold(v) }
    private func hold(_ v: NSView) {
        guard web.superview !== v else { return }
        web.removeFromSuperview(); web.frame = v.bounds; web.autoresizingMask = [.width, .height]; v.addSubview(web)
        Self.waiting.orderOut(nil)
        DispatchQueue.main.async { v.window?.makeFirstResponder(web) }      // the space bar is the desk's
    }
}
