import SwiftUI

/// Churchfront Signal, the design system for Churchfront software, dark theme. Build with these semantic tokens;
/// the brand core (Midnight, Grey, Refresh) is never tinted.
/// Ours: the greys, the accent and the corners come from the church's own look (ChurchBrand), which starts out as exactly these colours.
enum Signal {
    static func hex(_ s: String) -> Color { (RGBA(hex: s) ?? .black).color }

    // Areas are told apart by steps of neutral grey, lighter nearer the controls
    //. No tint, so content
    // colour reads true; colour is kept for meaning: accent, tally, status.
    static let bg = ChurchBrand.colours.bg.color              // ground: the slide grid, the darkest area
    static let surface = ChurchBrand.colours.surface.color         // panels: sidebars, inspector, monitors, dock
    static let surfaceHeader = ChurchBrand.colours.surfaceHeader.color   // tab bars and section headers inside panels
    static let chrome = ChurchBrand.colours.chrome.color          // the toolbar along the top
    static let surfaceRaised = ChurchBrand.colours.surfaceRaised.color   // menus, inputs, hovered rows
    static let surfaceSunken = hex("#0A0A0A")   // wells: video, meters
    static let line = ChurchBrand.colours.line.color            // hairlines, decorative
    static let lineStrong = hex("#6B6B6B")      // control borders, 3:1
    static let ink = hex("#E6E7E8")             // Grey, primary text
    static let inkMuted = hex("#ABABAB")        // secondary text
    static let inkSubtle = hex("#8A8A8A")       // metadata, placeholders
    static let accent = ChurchBrand.colours.accent.color          // Refresh: where you are
    static let accentStrong = ChurchBrand.colours.accentStrong.color
    static let accentSoft = ChurchBrand.colours.accentSoft.color      // selected rows, active chips
    static let action = ChurchBrand.colours.accent.color          // the one primary fill per view
    static let actionHover = ChurchBrand.colours.actionHover.color
    static let onAction = hex("#121212")
    static let focus = ChurchBrand.colours.accentStrong.color
    static let success = hex("#4FD8C4")
    static let successSoft = hex("#0A2B28")
    static let warning = hex("#F2B84B")
    static let warningSoft = hex("#2E2208")
    static let danger = hex("#FF6B5E")
    static let dangerSoft = hex("#34120F")
    static let onDanger = hex("#121212")
    static let program = hex("#EF4136")         // tally: on air only
    static let preview = hex("#4FD8C4")         // tally: next up
    static let glow = Color(.sRGB, red: 239 / 255, green: 65 / 255, blue: 54 / 255, opacity: 0.28)

    // Radii and heights
    static let rXS: CGFloat = ChurchBrand.colours.rXS, rSM: CGFloat = ChurchBrand.colours.rSM, rMD: CGFloat = ChurchBrand.colours.rMD, rLG: CGFloat = ChurchBrand.colours.rLG
    static let controlSM: CGFloat = 28, controlMD: CGFloat = 36, controlLG: CGFloat = 44

    // Type. Figtree only (bundled, see BundledFonts); system monospace for data.
    static func sans(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font { .custom("Figtree", size: size).weight(weight) }
    static let title = sans(28, .bold)          // ALL CAPS, five words at most
    static let heading = sans(20, .bold)
    static let subheading = sans(16, .semibold)
    static let statement = sans(20, .semibold)
    static let body = sans(14)
    static let bodySm = sans(13)
    static let label = sans(12, .bold)          // ALL CAPS, 0.09em
    static let eyebrow = sans(11, .bold)        // ALL CAPS, 0.14em
    static func mono(_ size: CGFloat = 13, _ weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .monospaced).monospacedDigit()
    }
    static let readout = Font.system(size: 32, weight: .medium, design: .monospaced).monospacedDigit()
}

/// The names the views were first written with, now pointing at Signal.
enum Brand {
    static let midnight = Signal.bg
    static let grey = Signal.ink
    static let refresh = Signal.accent
    static let well = Signal.surfaceSunken
    static let panel = Signal.surface
    static let raised = Signal.surfaceRaised
    static let hover = Signal.surfaceRaised
    static let line = Signal.line
    static let dim = Signal.inkMuted
    static let faint = Signal.inkSubtle
    static let live = Signal.accent
    static func font(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font { Signal.sans(size, weight) }
    static func mono(_ size: CGFloat, _ weight: Font.Weight = .medium) -> Font { Signal.mono(size, weight) }
}

extension View {
    /// Centres text or an SF Symbol on its cap height. SwiftUI centres the line box, which keeps room
    /// for descenders: in a bar, capitals then sit a point high and symbols a point low.
    func centeredOnCaps(_ size: CGFloat) -> some View {
        alignmentGuide(VerticalAlignment.center) { $0[.firstTextBaseline] - size * 0.35 }
    }
}

/// Figtree ships in the app (Resources/Fonts, SIL OFL 1.1) and is registered for this process only,
/// so the UI, themes and graphics don't fall back to the system font on a Mac without it.
enum BundledFonts {
    static func register() {
        var dir = Bundle.main.url(forResource: "Fonts", withExtension: nil)
        #if DEBUG
        if dir == nil {
            // A development build runs from .build, next to the project's Resources (as Bible does).
            dir = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
                .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Resources/Fonts")
        }
        #endif
        guard let dir, let files = try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) else { return }
        for url in files where url.pathExtension == "ttf" {
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }
}

/// Eyebrow: 11px, bold, ALL CAPS, tracked 0.14em. Accent by default.
struct Caps: View {
    var text: String
    var color: Color = Signal.inkSubtle
    init(_ text: String, color: Color = Signal.inkSubtle) { self.text = text; self.color = color }
    var body: some View {
        Text(L10n.t(text).uppercased()).font(Signal.eyebrow).tracking(11 * 0.14).foregroundStyle(color).centeredOnCaps(11)
    }
}

/// Label: 12px, bold, ALL CAPS, tracked 0.09em. Buttons, tabs, field labels.
struct LabelText: View {
    var text: String
    var size: CGFloat = 12
    init(_ text: String, size: CGFloat = 12) { self.text = text; self.size = size }
    var body: some View {
        Text(L10n.t(text).uppercased()).font(Signal.sans(size, .bold)).tracking(size * 0.09).lineLimit(1).centeredOnCaps(size)
    }
}

struct Hairline: View {
    var vertical = false
    var body: some View {
        Rectangle().fill(Signal.line).frame(width: vertical ? 1 : nil, height: vertical ? nil : 1)
    }
}

/// What the operator has selected. Not saved.
@MainActor
@Observable
final class UIState {
    static let shared = UIState()
    enum SidebarMode: String, CaseIterable {
        // Playlists first, then Library (the Ask tab went in). The first is the
        // playlist being run, so it is "Service"; every
        // playlist is listed in the Library.
        case playlists = "Service", library = "Library", looks = "Looks", canvases = "Canvases"
        /// The tabs Show mode leaves. Looks and Canvases are Programmer's.
        @MainActor static var visible: [SidebarMode] {
            allCases.filter { m in
                if m == .looks || m == .canvases { return UIState.shared.mode == .program }
                return UIState.shared.shows(m.gate)
            }
        }
        /// Service and Library show slides in the middle; Looks and Canvases have pages of their own.
        var showsSlides: Bool { self == .playlists || self == .library }
        var gate: ShowGate {
            switch self {
            case .playlists: .serviceTab
            case .library, .looks, .canvases: .libraryTab
            }
        }
    }
    enum Tool: String, CaseIterable {
        case timers = "Timers", messages = "Messages", props = "Overlays", macros = "Macros", stage = "Stage", sync = "Sync", record = "Record"
        /// The tools Show mode leaves.
        @MainActor static var visible: [Tool] { allCases.filter { UIState.shared.shows($0.gate) } }
        var gate: ShowGate {
            switch self {
            case .timers: .timers
            case .messages: .messages
            case .props: .overlays
            case .macros: .macros
            case .stage: .stage
            case .sync: .sync
            case .record: .record
            }
        }
        var icon: String {
            switch self {
            case .timers: "timer"
            case .messages: "text.bubble"
            case .props: "square.on.square"
            case .macros: "square.grid.2x2"
            case .stage: "display"
            case .sync: "arrow.triangle.2.circlepath"
            case .record: "record.circle"
            }
        }
    }

    var sidebar: SidebarMode = .playlists          // opens on the playlist
    var presentationID: UUID? {
        didSet {
            Live.shared.focusPresentationID = presentationID
            // Keep the playlist spot honest when a song is opened some other way.
            if let id = presentationID, let i = itemIndex,
               Live.shared.itemIndex(of: id, in: playlistID, near: i) != i {
                itemIndex = Live.shared.itemIndex(of: id, in: playlistID, near: nil)
            }
        }
    }
    var playlistID: UUID? { didSet { Live.shared.focusPlaylistID = playlistID } }
    var itemIndex: Int? { didSet { Live.shared.focusItemIndex = itemIndex } }
    var editing = false
    /// Customizing Show mode: every part shows with a badge to change it.
    var customizingShow = false { didSet { if !customizingShow { fitToShowMode() } } }
    /// Edit mode when Customize Show Mode began: Done goes back to it.
    var customizeFromEdit = false

    /// Moves off a tab or tool that Show mode hides.
    func fitToShowMode() {
        let tabs = SidebarMode.visible
        if !tabs.contains(sidebar), let first = tabs.first { sidebar = first }
        let tools = Tool.visible
        if !tools.contains(tool), let first = tools.first { tool = first }
    }
    /// The app's four modes. Operator runs Sunday (Show mode's gates still apply), Programmer
    /// builds the show (slides, macros, looks, canvases), Engineer patches the I/O, Broadcast runs the
    /// live stream. Kept between launches; an older "showMode" setting picks Operator or Programmer.
    enum Mode: String, CaseIterable, Identifiable {
        // Named for what you're doing, in this order: Show, Edit, Stream, Setup.
        case operate = "Show", program = "Edit", broadcast = "Stream", engineer = "Setup", scenes = "Plays"      // Plays: ours
        /// Older mode names, still read from settings and commands.
        static func named(_ s: String) -> Mode? {
            switch s.lowercased() {
            case "show", "operator", "operate": .operate
            case "edit", "programmer", "program": .program
            case "stream", "broadcast": .broadcast
            case "setup", "engineer": .engineer
            case "plays", "scenes", "пиеси", "сценки": .scenes
            default: nil
            }
        }
        /// Control-Command and this number switches to it, whether or not Stream is showing.
        var number: Int { switch self { case .operate: 1; case .program: 2; case .broadcast: 3; case .engineer: 4; case .scenes: 5 } }
        var id: String { rawValue }
        /// Stream shows only on a Mac that encodes the stream (Setup, Video in).
        @MainActor static var visible: [Mode] { allCases.filter { ($0 != .broadcast || Broadcast.shared.enabled) && ($0 != .scenes || ScenesDesk.shared.enabled) } }
        var icon: String {
            switch self {
            case .operate: "play.rectangle"
            case .program: "rectangle.on.rectangle"
            case .engineer: "cable.connector"
            case .broadcast: "dot.radiowaves.left.and.right"
            case .scenes: "theatermasks"
            }
        }
        var help: String {
            switch self {
            case .operate: L10n.t("Show: run the service (Control-Command-1)")
            case .program: L10n.t("Edit: slides, macros, looks and canvases (Control-Command-2)")
            case .broadcast: L10n.t("Stream: the live stream from this Mac (Control-Command-3)")
            case .engineer: L10n.t("Setup: video, audio, MIDI and network ins and outs (Control-Command-4)")
            case .scenes: L10n.t("Plays: the cue desk for stage plays (Control-Command-5)")
            }
        }
    }
    var mode: Mode = Mode.named(UserDefaults.standard.string(forKey: "uiMode") ?? "")
        ?? (UserDefaults.standard.bool(forKey: "showMode") ? .operate : .program) {
        didSet {
            UserDefaults.standard.set(mode.rawValue, forKey: "uiMode")
            UserDefaults.standard.set(mode == .operate, forKey: "showMode")
            if mode != .operate { customizingShow = false }
            // Programmer opens its drawer on the macros the first time, so dragging them onto slides is in reach.
            if mode == .program && !UserDefaults.standard.bool(forKey: "programmerDockSeeded") {
                UserDefaults.standard.set(true, forKey: "programmerDockSeeded")
                bottom = .macros; browserOff = false
            }
            if mode == .program, !Bottom.visible.contains(bottom) { bottom = .macros }
            if mode == .operate, !Bottom.visible.contains(bottom) { bottom = .media }
            fitToShowMode()
        }
    }
    /// Show mode is Operator now. Kept as a switch so commands, menus and gates still work:
    /// on is Operator, off is Programmer.
    var showMode: Bool {
        get { mode == .operate }
        set { mode = newValue ? .operate : .program }
    }
    /// What Programmer's right column shows: the picked slide, the macro open from the drawer,
    /// or the screens and tools column (outputs, timers, messages, overlays, stage, sync, record).
    enum InspectorFocus: String, CaseIterable { case slide = "Slide", macro = "Macro", tools = "Tools" }
    var inspector: InspectorFocus = .slide
    /// Broadcast mode's two pages.
    enum BroadcastPage: String, CaseIterable { case live = "Live", setup = "Setup" }
    var broadcastPage: BroadcastPage = .live
    /// Engineer mode's I/O pages.
    enum EngineerPage: String, CaseIterable, Identifiable {
        case videoOut = "Video out", videoIn = "Video in", audio = "Audio", midi = "MIDI", network = "Network", sync = "Sync and timecode"
        var id: String { rawValue }
        var icon: String {
            switch self {
            case .videoOut: "display"
            case .videoIn: "video"
            case .audio: "hifispeaker"
            case .midi: "pianokeys"
            case .network: "network"
            case .sync: "timer"
            }
        }
    }
    var engineerPage: EngineerPage = EngineerPage(rawValue: UserDefaults.standard.string(forKey: "engineerPage") ?? "") ?? .videoOut {
        didSet { UserDefaults.standard.set(engineerPage.rawValue, forKey: "engineerPage") }
    }
    /// The By the clock panel, opened from the clock strip.
    var clockPanel = false
    /// The screen picked on Programmer's Canvases page, and the look and screen picked on its Looks page.
    var canvasScreenID: UUID?
    var canvasID: UUID?
    var lookCell: LookCell?
    struct LookCell: Hashable { var look: UUID; var screen: UUID }
    /// What Edit mode is working on: slides, macros, or the screens and tools column.
    enum EditTab: String, CaseIterable, Identifiable {
        case slides = "Slides", macros = "Macros", tools = "Screens and tools"
        var id: String { rawValue }
        var icon: String {
            switch self {
            case .slides: "rectangle.on.rectangle"
            case .macros: "square.grid.2x2"
            case .tools: "slider.horizontal.3"
            }
        }
    }
    var editTab: EditTab = EditTab(rawValue: UserDefaults.standard.string(forKey: "editTab") ?? "") ?? .slides {
        didSet { UserDefaults.standard.set(editTab.rawValue, forKey: "editTab") }
    }
    /// The macro open in Edit mode's Macros tab.
    var macroToEdit: UUID? = UserDefaults.standard.string(forKey: "macroToEdit").flatMap(UUID.init) {
        didSet { UserDefaults.standard.set(macroToEdit?.uuidString ?? "", forKey: "macroToEdit") }
    }
    /// The CueStack panel in the left column. Kept between launches.
    var cueStackPanel: Bool = UserDefaults.standard.bool(forKey: "cueStackPanel") {
        didSet { UserDefaults.standard.set(cueStackPanel, forKey: "cueStackPanel") }
    }
    /// A playlist item the slide area should scroll to, set when one is
    /// picked in the sidebar or the service timeline; cleared once done.
    /// Every request bumps `playlistScrollTick`, so picking the same item
    /// again still scrolls even if an earlier request was never taken (the
    /// playlist view wasn't on screen, say from the editor).
    var playlistScroll: UUID? {
        didSet { if playlistScroll != nil { playlistScrollTick &+= 1 } }
    }
    var playlistScrollTick = 0
    /// The slide last clicked in the grid: what Copy, Paste and New slide work from.
    var selectedSlideID: UUID?
    /// Set to show the New slide sheet, after this slide (nil: at the end).
    var newSlideAfter: NewSlideRequest?
    /// Set to show the template sheet for a playlist.
    var templateFor: TemplateRequest?
    var search = ""
    /// Bumped by Edit > Find in Library: the library's search box takes the cursor.
    var focusSearch = 0
    /// The slide size, set at the foot of the slides and kept between launches.
    var thumbSize: Double = UserDefaults.standard.object(forKey: "thumbSize") as? Double ?? 220 {
        didSet { UserDefaults.standard.set(thumbSize, forKey: "thumbSize") }
    }
    /// Presentations whose settings row is open above their slides (closed by default).
    var openSettings: Set<UUID> = []
    /// The bottom dock's height, kept between launches.
    var dockHeight: Double = max(UIState.dockMin, UserDefaults.standard.object(forKey: "dockHeight") as? Double ?? UIState.dockDefault) {
        didSet { UserDefaults.standard.set(dockHeight, forKey: "dockHeight") }
    }
    static let dockDefault = 270.0   // the media and audio browser wants room; the service has its own strip
    static let dockMin = 180.0
    /// The Program and Next monitors' height, kept between launches.
    var monitorHeight: Double = UserDefaults.standard.object(forKey: "monitorHeight") as? Double ?? UIState.monitorDefault {
        didSet { UserDefaults.standard.set(monitorHeight, forKey: "monitorHeight") }
    }
    static let monitorDefault = 236.0
    /// The operator's own choice to hide the Program and Next monitors,
    /// kept between launches. Separate from Show mode's gate, which can also hide them.
    var monitorsOff: Bool = UserDefaults.standard.object(forKey: "monitorsOff") as? Bool ?? true {   // off by default
        didSet { UserDefaults.standard.set(monitorsOff, forKey: "monitorsOff") }
    }
    var monitorsVisible: Bool { !monitorsOff && shows(.monitors) }
    /// The operator's choice to hide the service rail or the media and audio browser, kept between launches.
    var serviceOff: Bool = UserDefaults.standard.object(forKey: "serviceOff") as? Bool ?? true {   // off by default
        didSet { UserDefaults.standard.set(serviceOff, forKey: "serviceOff") }
    }
    var browserOff: Bool = UserDefaults.standard.object(forKey: "browserOff") as? Bool ?? true {   // off by default
        didSet { UserDefaults.standard.set(browserOff, forKey: "browserOff") }
    }
    var serviceVisible: Bool { !serviceOff }
    /// The playlists bin under the service header, open or closed, kept between launches.
    var playlistBinOpen: Bool = UserDefaults.standard.bool(forKey: "playlistBinOpen") {
        didSet { UserDefaults.standard.set(playlistBinOpen, forKey: "playlistBinOpen") }
    }
    var browserVisible: Bool { !browserOff && shows(.bottomDock) }
    /// The Media or Audio button: opens the browser on it, or closes the browser when it's already showing it.
    func toggleBrowser(_ b: Bottom) {
        if browserVisible && bottom == b { browserOff = true } else { bottom = b; browserOff = false }
    }
    static let monitorMin = 110.0
    /// The inspector's screen previews, above its tools.
    var outputsHeight: Double = UserDefaults.standard.object(forKey: "outputsHeight") as? Double ?? UIState.outputsDefault {
        didSet { UserDefaults.standard.set(outputsHeight, forKey: "outputsHeight") }
    }
    static let outputsDefault = 310.0   // the default layout
    static let outputsMin = 60.0
    /// Library sections the operator has folded away, by name.
    var collapsed: Set<String> = Set(UserDefaults.standard.stringArray(forKey: "libraryCollapsed") ?? []) {
        didSet { UserDefaults.standard.set(Array(collapsed), forKey: "libraryCollapsed") }
    }
    var tool: Tool = Mode.named(UserDefaults.standard.string(forKey: "uiMode") ?? "") == .operate || UserDefaults.standard.bool(forKey: "showMode") ? .messages : .macros
    var bottom: Bottom = .media
    /// The service is its own strip. Programmer's drawer adds the macros (drag onto slides)
    /// and By the clock (everything timed) beside the media and audio.
    enum Bottom: String, CaseIterable {
        case macros = "Macros", clock = "By the clock", media = "Media", audio = "Audio"
        @MainActor static var visible: [Bottom] {
            UIState.shared.mode == .program ? allCases : [.media, .audio]
        }
    }
    var showImport = false
    var showTiming = false
    var showBible = false
    var showLyricPaste = false
}

extension Store {
    func binding(_ id: UUID) -> Binding<Presentation> {
        Binding(get: { self.presentation(id) ?? Presentation(id: id, name: "") },
                // An edit to one that has since been removed must not bring back a blank copy.
                set: { if self.presentation(id) != nil { self.update($0) } })
    }

    var showBinding: Binding<ShowConfig> {
        Binding(get: { self.show }, set: { self.show = $0; self.showChanged() })
    }
}

struct PanelHeader: View {
    var title: String
    var trailing: AnyView? = nil
    var body: some View {
        HStack(spacing: 8) {
            Caps(title, color: Signal.inkMuted)
            Spacer()
            if let trailing { trailing }
        }
        .padding(.horizontal, 16).frame(height: 32)
        .background(Signal.surfaceHeader)
    }
}

/// The signature shape: a true semicircle on the left, a straight edge
/// slanted about 12 degrees on the right (bottom right inset 0.211 x height).
struct SignatureShape: Shape {
    func path(in r: CGRect) -> Path {
        let h = r.height, rad = h / 2, inset = h * 0.211
        var p = Path()
        p.move(to: CGPoint(x: r.minX + rad, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX - inset, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX + rad, y: r.maxY))
        p.addArc(center: CGPoint(x: r.minX + rad, y: r.midY), radius: rad, startAngle: .degrees(90), endAngle: .degrees(270), clockwise: false)
        p.closeSubpath()
        return p
    }
}

/// The primary action, at most once per view.
struct PrimaryButton: View {
    var title: String
    var icon: String? = nil
    var height: CGFloat = Signal.controlMD
    var action: () -> Void
    @State private var hovering = false
    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                LabelText(title, size: height <= Signal.controlSM ? 11 : 12)
                if let icon { Image(systemName: icon).font(.system(size: 10, weight: .semibold)) }
            }
            .centeredOnCaps(height <= Signal.controlSM ? 11 : 12)   // on the stack: the frame below centres its box
            .foregroundStyle(Signal.onAction)
            .padding(.leading, height * 0.5)
            .padding(.trailing, height * 0.211 + 16)
            .frame(height: height)
            .background(SignatureShape().fill(hovering ? Signal.actionHover : Signal.action))
            .contentShape(SignatureShape())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.12), value: hovering)
    }
}

/// Secondary (the default) and quiet buttons. `active` marks a selected
/// choice with the accent wash, not a second primary.
struct PillButton: View {
    var title: String
    var active = false
    var prominent = false          // secondary with a strong border
    var quiet = false
    var height: CGFloat = Signal.controlSM
    var fill = false               // take the full width of a grid cell
    var action: () -> Void
    @State private var hovering = false
    var body: some View {
        Button(action: action) {
            LabelText(title, size: 11)
                .padding(.horizontal, 12)
                .frame(height: height)
                .frame(minWidth: 40, maxWidth: fill ? .infinity : nil)
                .contentShape(Rectangle())
                .foregroundStyle(active ? Signal.accent : (quiet ? (hovering ? Signal.ink : Signal.inkMuted) : Signal.ink))
                .background(RoundedRectangle(cornerRadius: Signal.rSM).fill(active ? Signal.accentSoft : (hovering ? Signal.surfaceRaised : .clear)))
                .overlay(RoundedRectangle(cornerRadius: Signal.rSM)
                    .stroke(quiet || active ? .clear : (hovering ? Signal.inkSubtle : Signal.lineStrong), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.12), value: hovering)
    }
}

/// Tabs: ALL CAPS labels, the active one in accent with a 2px underline.
struct Segments<T: Hashable>: View {
    var items: [(T, String)]
    @Binding var selection: T
    var spacing: CGFloat = 20
    var size: CGFloat = 11
    /// Share the width equally, and shrink a long label (German) rather than run past the edge.
    var fills = false
    /// Ours: words of very different lengths (Служба, Библиотека) take the room each needs, not an equal share.
    private var snug: Bool {
        let n = items.map { L10n.t($0.1).count }
        return fills && (n.max() ?? 0) > (n.min() ?? 0) + 3
    }
    var body: some View {
        Group {
            // All of them in one size, the largest that fits the rail.
            if snug { ViewThatFits(in: .horizontal) { ForEach([0, 0.5, 1, 1.5, 2, 2.5, 3, 3.5], id: \.self) { row(size - $0) } } } else { row(size) }
        }
        .overlay(alignment: .bottom) { Hairline() }
    }
    private func row(_ size: CGFloat) -> some View {
        HStack(spacing: snug ? 0 : spacing) {
            ForEach(items, id: \.0) { item in
                let on = selection == item.0
                if snug && item.0 != items.first?.0 { Spacer(minLength: 7) }
                Button { selection = item.0 } label: {
                    LabelText(item.1, size: size)
                        .lineLimit(1).minimumScaleFactor(snug ? 1 : 0.6).fixedSize(horizontal: snug, vertical: false)
                        .frame(maxWidth: fills && !snug ? .infinity : nil)
                        .foregroundStyle(on ? Signal.accent : Signal.inkSubtle)
                        .frame(height: 36)
                        .overlay(alignment: .bottom) { Rectangle().fill(on ? Signal.accent : .clear).frame(height: 2) }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain).layoutPriority(snug ? 1 : 0)
            }
            if !fills { Spacer(minLength: 0) }
        }
    }
}

/// The broadcast tally: program is on air, preview is next up.
struct Tally: View {
    enum State { case program, preview, off }
    var state: State
    var label: String
    var body: some View {
        HStack(spacing: 6) {
            Circle().fill(state == .program ? Signal.onDanger : (state == .preview ? Signal.preview : Signal.inkSubtle)).frame(width: 7, height: 7)
            Text(L10n.t(label).uppercased()).font(Signal.sans(10, .bold)).tracking(10 * 0.12)
        }
        .foregroundStyle(state == .program ? Signal.onDanger : (state == .preview ? Signal.preview : Signal.inkSubtle))
        .padding(.leading, 7).padding(.trailing, 10).frame(height: 20)
        .background(Capsule().fill(state == .program ? Signal.program : Signal.surfaceSunken))
        .overlay(Capsule().stroke(state == .preview ? Signal.preview : (state == .off ? Signal.line : .clear), lineWidth: 1))
        .background(Capsule().stroke(state == .program ? Signal.glow : .clear, lineWidth: 6))
    }
}

/// A short status word on its own wash.
struct Badge: View {
    enum Tone { case neutral, accent, success, warning, danger }
    var text: String
    var tone: Tone = .neutral
    var dot = false
    var body: some View {
        let (fg, bg): (Color, Color) = {
            switch tone {
            case .neutral: (Signal.inkMuted, Signal.surfaceRaised)
            case .accent: (Signal.accent, Signal.accentSoft)
            case .success: (Signal.success, Signal.successSoft)
            case .warning: (Signal.warning, Signal.warningSoft)
            case .danger: (Signal.danger, Signal.dangerSoft)
            }
        }()
        HStack(spacing: 4) {
            if dot { Circle().fill(fg).frame(width: 6, height: 6) }
            Text(L10n.t(text).uppercased()).font(Signal.sans(10, .bold)).tracking(10 * 0.09)
        }
        .foregroundStyle(fg)
        .padding(.horizontal, 7).frame(height: 20)
        .background(RoundedRectangle(cornerRadius: Signal.rSM).fill(bg))
        .overlay(RoundedRectangle(cornerRadius: Signal.rSM).stroke(tone == .neutral ? Signal.line : .clear))
    }
}

/// The Switch: an instant on and off setting.
struct SignalSwitch: View {
    var label: String
    @Binding var isOn: Bool
    var body: some View {
        Button { isOn.toggle() } label: {
            HStack(spacing: 8) {
                ZStack(alignment: isOn ? .trailing : .leading) {
                    Capsule().fill(isOn ? Signal.accent : Signal.surfaceSunken)
                        .overlay(Capsule().stroke(isOn ? Signal.accent : Signal.lineStrong))
                    Circle().fill(isOn ? Signal.bg : Signal.inkSubtle).frame(width: 14, height: 14).padding(2)
                }
                .frame(width: 36, height: 20)
                if !label.isEmpty { Text(L10n.t(label)).font(Signal.bodySm).foregroundStyle(Signal.ink) }
            }
        }
        .buttonStyle(.plain)
        .animation(.easeOut(duration: 0.14), value: isOn)
    }
}

/// The CueScreens mark: the Churchfront icon's top piece (from the brand
/// kit EPS) and a copy spun 180 degrees below it, the copy's upturned end
/// level with the top piece's lower end. Same as Tools/make_logo.swift "twin".
struct CueScreensMark: Shape {
    enum Part { case whole, upper, lower }
    var part: Part = .whole

    static let cgPath: CGPath = {
        let top = CGMutablePath()
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
        top.move(to: pt(452.738, 0.155932))
        top.addLine(to: pt(424.208, 128.126))
        top.addLine(to: pt(180.694, 128.126))
        top.addCurve(to: pt(139.939, 145.041), control1: pt(164.8, 128.126), control2: pt(150.332, 134.648))
        top.addCurve(to: pt(123.026, 185.797), control1: pt(129.343, 155.434), control2: pt(123.026, 169.901))
        top.addCurve(to: pt(176.008, 243.263), control1: pt(123.026, 215.955), control2: pt(146.256, 240.815))
        top.addLine(to: pt(149.517, 367.768))
        top.addCurve(to: pt(0.148132, 185.797), control1: pt(64.3384, 351.06), control2: pt(0.148132, 275.865))
        top.addCurve(to: pt(185.789, 0.155932), control1: pt(0.148132, 83.2961), control2: pt(83.2896, 0.155932))
        top.closeSubpath()
        var spin = CGAffineTransform(a: -1, b: 0, c: 0, d: -1, tx: 452.886, ty: 243.669 + 367.768)
        let p = CGMutablePath()
        p.addPath(top)
        p.addPath(top.copy(using: &spin)!)
        return p
    }()
    /// The two pieces on their own, in the same frame as the whole.
    static let upperPath: CGPath = { var parts = cgPath.componentsSeparated(); return parts.removeFirst() }()
    static let lowerPath: CGPath = { cgPath.componentsSeparated().last! }()

    func path(in rect: CGRect) -> Path {
        let box = Self.cgPath.boundingBoxOfPath
        let scale = min(rect.width / box.maxX, rect.height / box.maxY)
        let piece = part == .upper ? Self.upperPath : part == .lower ? Self.lowerPath : Self.cgPath
        return Path(piece).applying(CGAffineTransform(scaleX: scale, y: scale)
            .concatenating(CGAffineTransform(translationX: rect.midX - box.maxX * scale / 2, y: rect.midY - box.maxY * scale / 2)))
    }
}

/// Ours: the app's own mark, a wide wall over two smaller screens, each showing its own thing: words, a picture and a sound.
/// Drawn on a 100 by 88 board, fitted to the frame; the app icon is the same drawing (ShotsSelfTest writes it).
struct CueScreensLogo: View {
    static let light = Signal.hex("#DDF0FB"), mid = Signal.hex("#6FB3E3"), dark = Signal.hex("#2C5C84"), warm = Signal.hex("#F2C46D")
    var body: some View {
        Canvas { ctx, size in
            let s = min(size.width / 100, size.height / 88), ox = (size.width - 100 * s) / 2, oy = (size.height - 88 * s) / 2
            func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat) -> Path {
                Path(roundedRect: CGRect(x: ox + x * s, y: oy + y * s, width: w * s, height: h * s), cornerRadius: r * s, style: .continuous)
            }
            ctx.fill(box(0, 0, 100, 44, 8), with: .color(Self.light))
            ctx.fill(box(16, 12, 68, 7.5, 3.7), with: .color(Self.dark))
            ctx.fill(box(27, 25, 46, 7.5, 3.7), with: .color(Self.mid))
            ctx.fill(box(0, 51, 57, 37, 7), with: .color(Self.mid))
            var play = Path()
            play.move(to: CGPoint(x: ox + 22 * s, y: oy + 60 * s)); play.addLine(to: CGPoint(x: ox + 38 * s, y: oy + 69.5 * s)); play.addLine(to: CGPoint(x: ox + 22 * s, y: oy + 79 * s)); play.closeSubpath()
            ctx.fill(play, with: .color(Self.light))
            ctx.fill(box(64, 51, 36, 37, 7), with: .color(Self.warm))
            ctx.fill(box(72, 62, 20, 5, 2.5), with: .color(Self.dark)); ctx.fill(box(72, 72, 13, 5, 2.5), with: .color(Self.dark))
        }
    }
}

/// The app icon at any size: the mark on the app's dark ground, with the usual margin around it.
struct AppIconArt: View {
    var side: CGFloat
    var body: some View {
        let tile = side * 0.805
        ZStack {
            RoundedRectangle(cornerRadius: tile * 0.225, style: .continuous)
                .fill(LinearGradient(colors: [Signal.hex("#24384A"), Signal.hex("#0E1620")], startPoint: .top, endPoint: .bottom))
                .overlay(RoundedRectangle(cornerRadius: tile * 0.225, style: .continuous).strokeBorder(Color.white.opacity(0.14), lineWidth: max(0.5, side / 256)))
                .frame(width: tile, height: tile).shadow(color: .black.opacity(0.35), radius: side * 0.012, y: side * 0.008)
            CueScreensLogo().frame(width: tile * 0.66, height: tile * 0.6)
        }
        .frame(width: side, height: side)
    }
}

/// Tabs as an icon over a short name, sharing the width evenly, for a narrow
/// panel with many tools. Names give way to icons alone before they would be
/// cut short; the help text names each tab either way.
struct IconTabs<T: Hashable>: View {
    var items: [(T, String, String)]       // value, name, SF Symbol
    @Binding var selection: T

    var body: some View {
        ViewThatFits(in: .horizontal) {
            row(labels: true)
            row(labels: false)
        }
        .overlay(alignment: .bottom) { Hairline() }
    }

    private func row(labels: Bool) -> some View {
        HStack(spacing: 0) {
            ForEach(items, id: \.0) { item in
                let on = selection == item.0
                Button { selection = item.0 } label: {
                    VStack(spacing: 3) {
                        Image(systemName: item.2).font(.system(size: 13))
                        if labels { Text(L10n.t(item.1)).font(Signal.sans(10, .semibold)).lineLimit(1).fixedSize() }
                    }
                    .foregroundStyle(on ? Signal.accent : Signal.inkMuted)
                    .padding(.horizontal, 4)
                    .frame(maxWidth: .infinity).frame(height: labels ? 44 : 36)
                    .background(on ? Signal.accentSoft : .clear)
                    .overlay(alignment: .bottom) { Rectangle().fill(on ? Signal.accent : .clear).frame(height: 2) }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(item.1)
            }
        }
    }
}
