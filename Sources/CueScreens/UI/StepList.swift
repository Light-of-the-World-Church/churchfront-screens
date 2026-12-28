import SwiftUI
import UniformTypeIdentifiers

// MARK: - Steps in words

/// What an action is about, as a short tag (LOOK, LIGHTS, LED) and a plain sentence, so a slide's cues and a
/// macro's steps read like a run sheet. Shared by Edit mode's slide panel and macro editor, and by the hover
/// previews in Show mode.
extension Action {
    @MainActor var stepTag: String {
        if isLighting { return L10n.t("Lights") }
        switch self {
        case .setLook: return L10n.t("Look")
        case .setStageLayout, .stageMessage, .hideStageMessage: return L10n.t("Stage")
        case .canvasMedia, .spanCanvas: return L10n.t("Screens")
        case .playMedia(let m): return m.kind == .audio ? L10n.t("Audio") : L10n.t("Media")
        case .pauseMedia, .resumeMedia: return L10n.t("Media")
        case .playAudioPlaylist, .nextTrack, .stopAudio: return L10n.t("Music")
        case .startTimer, .stopTimer, .resetTimer, .startTimerFrom: return L10n.t("Timer")
        case .toggleProp: return L10n.t("Overlay")
        case .showMessage, .hideMessage: return L10n.t("Message")
        case .clearAll, .clear, .clearToLogo: return L10n.t("Clear")
        case .wait: return L10n.t("Wait")
        case .macro: return L10n.t("Macro")
        case .next, .previous, .nextItem, .previousItem, .triggerSlide, .triggerPlaylistItem, .triggerGroup: return L10n.t("Slides")
        case .showMode: return L10n.t("Mode")
        case .sendMIDI: return "MIDI"
        case .sendTCP, .sendUDP, .sendOSC, .sendRossTalk, .http: return L10n.t("Send")
        }
    }

    /// A lighting cue: a "Lights: ..." macro, or a Lightkey OSC cue.
    @MainActor var isLighting: Bool {
        switch self {
        case .macro(let id): return Store.shared.show.macros.first { $0.id == id }?.name.lowercased().hasPrefix("lights") ?? false
        case .sendOSC(_, let port, _, _): return port == Lightkey.port
        default: return false
        }
    }

    @MainActor var sentence: String {
        let s = Store.shared.show
        func canvasName(_ id: UUID) -> String { s.canvases.first { $0.id == id }?.name ?? L10n.t("A canvas") }
        switch self {
        case .setLook(let id): return L10n.t("Every screen to the \(s.looks.first { $0.id == id }?.name ?? L10n.t("chosen")) look")
        case .setStageLayout(let screen, let id):
            let where_ = screen.flatMap { sid in s.screens.first { $0.id == sid }?.name } ?? L10n.t("Stage")
            return L10n.t("\(where_) shows the \(s.stageLayouts.first { $0.id == id }?.name ?? L10n.t("chosen")) layout")
        case .canvasMedia(let c, let m):
            if let m { return L10n.t("\(canvasName(c)) plays \(m.name)") + (m.loop ? L10n.t(", looping") : "") }
            return L10n.t("\(canvasName(c)) goes back to the main media")
        case .spanCanvas(let c, let on):
            return on == false ? L10n.t("\(canvasName(c)): each screen its own media") : L10n.t("\(canvasName(c)): media across its screens")
        case .playMedia(let m): return L10n.t("Play \(m.name)") + (m.loop ? L10n.t(", looping") : "")
        case .playAudioPlaylist(let id): return L10n.t("Play the \(s.audioPlaylists.first { $0.id == id }?.name ?? L10n.t("chosen")) music")
        case .stopAudio: return L10n.t("Fade out the music")
        case .nextTrack: return L10n.t("Skip to the next song in the music")
        case .clear(let l): return L10n.t("Clear the \(L10n.t(l.title).lowercased()) layer")
        case .clearAll: return L10n.t("Clear every layer")
        case .clearToLogo: return L10n.t("Clear to the logo")
        case .wait(let t): return L10n.t("Wait \(t == t.rounded() ? String(Int(t)) : String(format: "%.1f", t)) s")
        case .stageMessage(let m): return L10n.t("Stage message: \(m)")
        case .triggerSlide(let pid, let i):
            return L10n.t("\(Store.shared.presentation(pid)?.name ?? L10n.t("A presentation")), slide \(i + 1) goes up")
        case .triggerPlaylistItem(let pl, let item, let i):
            guard let list = Store.shared.playlist(pl), list.items.indices.contains(item) else { return named }
            if case .presentation(let pid) = list.items[item].kind, let p = Store.shared.presentation(pid) { return L10n.t("\(p.name), slide \(i + 1) goes up") }
            return named
        case .triggerGroup(let g): return L10n.t("Jump to \(g)")
        default: return named
        }
    }
}

/// "Set up by AI" or "Set up by you", from a slide's `cuesBy` or a macro's `stepsBy`.
struct ByBadge: View {
    var by: String?
    var body: some View {
        if let by {
            let ai = by == "ai"
            HStack(spacing: 4) {
                Image(systemName: ai ? "sparkles" : "person.fill").font(.system(size: 9, weight: .semibold))
                Text(ai ? L10n.t("Set up by AI") : L10n.t("Set up by you")).font(Signal.sans(10, .bold)).tracking(0.6).textCase(.uppercase)
            }
            .foregroundStyle(ai ? Signal.accent : Signal.inkMuted)
            .padding(.horizontal, 6).frame(height: 18)
            .background(RoundedRectangle(cornerRadius: Signal.rXS).fill(ai ? Signal.accentSoft : Signal.surfaceRaised))
            .help(ai ? L10n.t("Claude set these up through the \(AppIdentity.name) connector. Change anything; it becomes yours.")
                     : L10n.t("Someone at this Mac set these up"))
        }
    }
}

/// The tag in front of a step: its kind, in its category's colour.
struct StepTag: View {
    var action: Action
    var body: some View {
        Text(L10n.t(action.stepTag).uppercased())
            .font(Signal.mono(9, .bold)).tracking(0.6)
            .foregroundStyle(CommandChip.tint(for: action))
            .frame(width: 58, height: 18)
            .background(RoundedRectangle(cornerRadius: Signal.rXS).fill(CommandChip.tint(for: action).opacity(0.16)))
    }
}

// MARK: - The list

/// A list of steps, in order: a slide's cues or a macro's steps. Each reads as a sentence; click to change it,
/// drag the handle to reorder, x to remove. "Add a step" offers what the show has, by kind.
struct StepList: View {
    @Binding var actions: [Action]
    var numbered = true
    var empty = L10n.t("Nothing yet.")
    var excludeMacro: UUID? = nil
    @State private var editing: Int?
    @State private var dropTarget: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if actions.isEmpty {
                Text(L10n.t(empty)).font(Signal.sans(12)).foregroundStyle(Signal.inkSubtle)
                    .padding(10).frame(maxWidth: .infinity, alignment: .leading)
                    .overlay(RoundedRectangle(cornerRadius: Signal.rSM).stroke(Signal.line, style: StrokeStyle(lineWidth: 1, dash: [4])))
            }
            ForEach(Array(actions.enumerated()), id: \.offset) { i, a in
                row(i, a)
                    .overlay(alignment: .top) { if dropTarget == i { Rectangle().fill(Signal.accent).frame(height: 2) } }
                    .onDrop(of: [.plainText], isTargeted: Binding(get: { dropTarget == i }, set: { dropTarget = $0 ? i : (dropTarget == i ? nil : dropTarget) })) { items in
                        move(items, to: i)
                    }
            }
            AddStepMenu(excludeMacro: excludeMacro) { actions.append($0) }
                .padding(.top, 8)
        }
    }

    private func row(_ i: Int, _ a: Action) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "line.3.horizontal").font(.system(size: 10)).foregroundStyle(Signal.inkSubtle)
                .frame(width: 14, height: 24).contentShape(Rectangle())
                .onDrag { NSItemProvider(object: "step:\(i)" as NSString) }
                .help(L10n.t("Drag to change the order"))
            if numbered { Text("\(i + 1)").font(Signal.mono(11)).foregroundStyle(Signal.inkSubtle).frame(width: 16, alignment: .trailing) }
            StepTag(action: a)
            Button { editing = i } label: {
                Text(L10n.t(a.sentence)).font(Signal.sans(13)).foregroundStyle(Signal.ink).lineLimit(2)
                    .multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(L10n.t("Change this step"))
            .popover(isPresented: Binding(get: { editing == i }, set: { if !$0 { editing = nil } }), arrowEdge: .leading) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack { StepTag(action: a); Text(L10n.t(a.sentence)).font(Signal.sans(12, .semibold)).lineLimit(2) }
                    ActionEditor(action: Binding(get: { actions[safe: i] ?? .next }, set: { if actions.indices.contains(i) { actions[i] = $0 } }))
                    if case .macro(let id) = a {
                        Button(L10n.t("Edit the \(Store.shared.show.macros.first { $0.id == id }?.name ?? "") macro")) {
                            editing = nil
                            UIState.shared.macroToEdit = id
                            UIState.shared.editTab = .macros
                        }
                    }
                }
                .padding(14).frame(width: 320)
            }
            Button { actions.remove(at: i) } label: { Image(systemName: "xmark").font(.system(size: 9, weight: .bold)) }
                .buttonStyle(.plain).foregroundStyle(Signal.inkSubtle).frame(width: 20, height: 20)
                .help(L10n.t("Remove this step"))
        }
        .padding(.vertical, 5)
        .overlay(alignment: .bottom) { Rectangle().fill(Signal.line).frame(height: 1) }
    }

    private func move(_ items: [NSItemProvider], to target: Int) -> Bool {
        guard let item = items.first else { return false }
        _ = item.loadObject(ofClass: NSString.self) { obj, _ in
            guard let s = obj as? String, s.hasPrefix("step:"), let from = Int(s.dropFirst(5)) else { return }
            DispatchQueue.main.async {
                guard actions.indices.contains(from), from != target else { return }
                let a = actions.remove(at: from)
                actions.insert(a, at: min(from < target ? target - 1 : target, actions.count))
                dropTarget = nil
            }
        }
        return true
    }
}

/// "Add a step": what the show has, by kind, then every raw command under More.
struct AddStepMenu: View {
    var excludeMacro: UUID? = nil
    var add: (Action) -> Void
    var store = Store.shared

    var body: some View {
        let s = store.show
        Menu {
            if !s.looks.isEmpty { Section(L10n.t("Look")) { ForEach(s.looks) { l in Button(L10n.t("Every screen to \(l.name)")) { add(.setLook(l.id)) } } } }
            let lights = s.macros.filter { $0.name.lowercased().hasPrefix("lights") && $0.id != excludeMacro }
            if !lights.isEmpty { Menu(L10n.t("Lights")) { ForEach(lights) { m in Button(m.name) { add(.macro(m.id)) } } } }
            if !s.canvases.isEmpty || !s.media.isEmpty {
                Menu(L10n.t("Screens and media")) {
                    ForEach(s.canvases) { c in
                        Button(L10n.t("\(c.name) plays…")) {
                            MediaChooser.open(MediaChooser.shown) { m in var r = m; if r.kind == .video { r.loop = true }; add(.canvasMedia(canvas: c.id, media: r)) }
                        }
                        Button(L10n.t("\(c.name) back to the main media")) { add(.canvasMedia(canvas: c.id, media: nil)) }
                    }
                    if !s.media.isEmpty { Button(L10n.t("Every screen plays…")) { MediaChooser.open(MediaChooser.any) { add(.playMedia($0)) } } }
                }
            }
            if !s.stageLayouts.isEmpty { Menu(L10n.t("Stage")) { ForEach(s.stageLayouts) { l in Button(L10n.t("Stage shows \(l.name)")) { add(.setStageLayout(screen: nil, layout: l.id)) } } } }
            Menu(L10n.t("Music")) {
                ForEach(s.audioPlaylists) { p in Button(L10n.t("Play \(p.name)")) { add(.playAudioPlaylist(p.id)) } }
                Button(L10n.t("Fade out the music")) { add(.stopAudio) }
                Button(L10n.t("Next song")) { add(.nextTrack) }
            }
            if !s.timers.isEmpty {
                Menu(L10n.t("Timer")) { ForEach(s.timers) { t in
                    Button(L10n.t("Start \(t.name)")) { add(.startTimer(t.id)) }
                    if t.kind == .countdown { Button(L10n.t("Start \(t.name) from a time")) { add(.startTimerFrom(t.id, t.duration)) } }
                    Button(L10n.t("Reset \(t.name)")) { add(.resetTimer(t.id)) }
                    Button(L10n.t("Stop \(t.name)")) { add(.stopTimer(t.id)) }
                } }
            }
            if !s.props.isEmpty || !s.messages.isEmpty {
                Menu(L10n.t("Overlay or message")) {
                    ForEach(s.props) { p in Button(L10n.t("Overlay \(p.name)")) { add(.toggleProp(p.id)) } }
                    ForEach(s.messages) { m in Button(L10n.t("Message \(m.name)")) { add(.showMessage(m.id, [:])) } }
                    Button(L10n.t("Hide the message")) { add(.hideMessage) }
                }
            }
            Menu(L10n.t("Clear")) {
                Button(L10n.t("Clear every layer")) { add(.clearAll) }
                Button(L10n.t("Clear to the logo")) { add(.clearToLogo) }
                ForEach(Layer.allCases) { l in Button(L10n.t("Clear the \(L10n.t(l.title).lowercased()) layer")) { add(.clear(l)) } }
            }
            Button(L10n.t("Wait 1 second")) { add(.wait(1)) }
            let others = s.macros.filter { !$0.name.lowercased().hasPrefix("lights") && $0.id != excludeMacro }
            if !others.isEmpty { Menu(L10n.t("Run a macro")) { ForEach(others) { m in Button(m.name) { add(.macro(m.id)) } } } }
            Divider()
            AddActionMenu(add: add)
        } label: {
            Label(L10n.t("Add a step"), systemImage: "plus").font(Signal.sans(12, .semibold))
        }
        .menuStyle(.button).fixedSize()
        .help(L10n.t("Add something that happens here, by kind"))
    }
}

// MARK: - Hover previews (Show mode)

/// A small picture of what a slide or macro will do, for a hover in Show mode: each step as a tag and a
/// sentence, with who set it up.
struct StepsPreview: View {
    var title: String
    var actions: [Action]
    var by: String?
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text(L10n.t(title).uppercased()).font(Signal.sans(11, .bold)).tracking(1.2).foregroundStyle(Signal.accent).lineLimit(1)
                Spacer(minLength: 8)
                ByBadge(by: by)
            }
            if actions.isEmpty { Text(L10n.t("Nothing extra happens.")).font(Signal.sans(12)).foregroundStyle(Signal.inkSubtle) }
            ForEach(Array(actions.prefix(10).enumerated()), id: \.offset) { i, a in
                HStack(spacing: 8) {
                    Text("\(i + 1)").font(Signal.mono(10)).foregroundStyle(Signal.inkSubtle).frame(width: 14, alignment: .trailing)
                    StepTag(action: a)
                    Text(L10n.t(a.sentence)).font(Signal.sans(12)).foregroundStyle(Signal.ink).lineLimit(2)
                    Spacer(minLength: 0)
                }
            }
            if actions.count > 10 { Text(L10n.t("and \(actions.count - 10) more")).font(Signal.sans(11)).foregroundStyle(Signal.inkSubtle) }
        }
        .padding(12).frame(width: 340, alignment: .leading)
        .background(Signal.surfaceRaised)
    }
}

/// Shows a StepsPreview after the pointer rests on the view for 0.6 s; leaving closes it.
struct HoverSteps: ViewModifier {
    var title: String
    var actions: () -> [Action]
    var by: String?
    @State private var shown = false
    @State private var task: Task<Void, Never>?

    func body(content: Content) -> some View {
        content
            .onHover { inside in
                task?.cancel()
                if inside {
                    task = Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 600_000_000)
                        if !Task.isCancelled { shown = true }
                    }
                } else { shown = false }
            }
            .popover(isPresented: $shown, arrowEdge: .bottom) { StepsPreview(title: title, actions: actions(), by: by) }
    }
}

extension View {
    /// A picture of what these steps do, shown after a short hover.
    func hoverSteps(_ title: String, by: String?, _ actions: @escaping () -> [Action]) -> some View {
        modifier(HoverSteps(title: title, actions: actions, by: by))
    }
}
