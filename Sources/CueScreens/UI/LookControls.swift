import SwiftUI

// Our addition (not in Churchfront Screens): the editor's controls for what the church's looks use: gradients with several
// colors, more shapes, dashed outlines, letters cut out of their box, exact line metrics, and boxes that follow a timer.

/// One line of a narrow inspector.
struct LookRow<C: View>: View {
    var label: String
    var width: CGFloat = 92
    @ViewBuilder var content: () -> C
    init(_ label: String, width: CGFloat = 92, @ViewBuilder _ content: @escaping () -> C) { self.label = label; self.width = width; self.content = content }
    var body: some View {
        HStack {
            Text(L10n.t(label)).foregroundStyle(Signal.inkMuted).frame(width: width, alignment: .leading)
            content()
        }
    }
}

extension TextGradient {
    init(_ colors: [RGBA], angle: Double = 45, radial: Bool = false) {
        self.init()
        self.angle = angle; self.radial = radial
        stops = colors.enumerated().map { GradientStop(color: $1, at: colors.count < 2 ? 0 : Double($0) / Double(colors.count - 1)) }
        color = colors.last ?? color
    }

    /// Ready-made ones; the first five are the church's Christmas 2026 letters.
    static let presets: [(name: String, gradient: TextGradient)] = [
        (L10n.t("Ice"), TextGradient([RGBA(hex: "#5AD1F2") ?? .white, RGBA(hex: "#4F8CFF") ?? .white])),
        (L10n.t("Gold"), TextGradient([RGBA(hex: "#FFE29A") ?? .white, RGBA(hex: "#F2B33D") ?? .white])),
        (L10n.t("Fire"), TextGradient([RGBA(hex: "#FFC25A") ?? .white, RGBA(hex: "#FF6A3D") ?? .white])),
        (L10n.t("Mint"), TextGradient([RGBA(hex: "#9CF5D0") ?? .white, RGBA(hex: "#3CC9A7") ?? .white])),
        (L10n.t("Violet"), TextGradient([RGBA(hex: "#D9B8FF") ?? .white, RGBA(hex: "#8E6BFF") ?? .white])),
        (L10n.t("Silver"), TextGradient([.white, RGBA(hex: "#B9C2CE") ?? .white], angle: 90)),
        (L10n.t("Sunset"), TextGradient([RGBA(hex: "#FFD36E") ?? .white, RGBA(hex: "#FF7A8A") ?? .white, RGBA(hex: "#8A6BFF") ?? .white])),
    ]
}

/// Colors, places, angle and shape of a gradient. `base` is the color it starts from while it has none of its own.
struct GradientEditor: View {
    @Binding var gradient: TextGradient
    var base: RGBA

    private var stops: [GradientStop] { gradient.colors(over: base) }
    private func set(_ s: [GradientStop]) { gradient.stops = s; if let l = s.max(by: { $0.at < $1.at }) { gradient.color = l.color } }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                RoundedRectangle(cornerRadius: 4)
                    .fill(.linearGradient(Gradient(stops: stops.map { .init(color: $0.color.color, location: $0.at) }).colorSpace(.device), startPoint: .leading, endPoint: .trailing))
                    .frame(height: 16)
                    .overlay(RoundedRectangle(cornerRadius: 4).stroke(Signal.line))
                Menu(L10n.t("Presets")) {
                    ForEach(TextGradient.presets, id: \.name) { p in
                        Button(p.name) { gradient.stops = p.gradient.stops; gradient.color = p.gradient.color }
                    }
                    Divider()
                    Button(L10n.t("Turn around")) { set(stops.map { GradientStop(color: $0.color, at: 1 - $0.at) }.sorted { $0.at < $1.at }) }
                    Button(L10n.t("Space evenly")) {
                        let s = stops
                        set(s.enumerated().map { GradientStop(color: $1.color, at: s.count < 2 ? 0 : Double($0) / Double(s.count - 1)) })
                    }
                }.fixedSize()
            }
            ForEach(stops.indices, id: \.self) { i in
                HStack(spacing: 6) {
                    ColorPicker("", selection: Binding(get: { stops.indices.contains(i) ? stops[i].color.color : .white },
                                                       set: { c in var s = stops; if s.indices.contains(i) { s[i].color = RGBA(c); set(s) } })).labelsHidden()
                    Slider(value: Binding(get: { stops.indices.contains(i) ? stops[i].at : 0 },
                                          set: { v in
                                              // A color stays between its neighbours, so the one being dragged never changes places.
                                              var s = stops
                                              guard s.indices.contains(i) else { return }
                                              let lo = i > 0 ? s[i - 1].at : 0, hi = i + 1 < s.count ? s[i + 1].at : 1
                                              s[i].at = min(max(v, lo), max(lo, hi)); set(s)
                                          }), in: 0...1)
                    Text(L10n.t("\(Int(((stops.indices.contains(i) ? stops[i].at : 0) * 100).rounded()))%")).font(Signal.mono(11)).frame(width: 36, alignment: .trailing)
                    Button { var s = stops; if s.count > 2, s.indices.contains(i) { s.remove(at: i); set(s) } } label: { Image(systemName: "minus.circle") }
                        .buttonStyle(.borderless).disabled(stops.count < 3).help(L10n.t("Take this color out"))
                }
            }
            HStack {
                Button {
                    var s = stops
                    let a = s[max(0, s.count - 2)], b = s[s.count - 1]
                    s.insert(GradientStop(color: RGBA(r: (a.color.r + b.color.r) / 2, g: (a.color.g + b.color.g) / 2, b: (a.color.b + b.color.b) / 2,
                                                      a: (a.color.a + b.color.a) / 2), at: (a.at + b.at) / 2), at: s.count - 1)
                    set(s)
                } label: { Label(L10n.t("Add a color"), systemImage: "plus") }.buttonStyle(.borderless).disabled(stops.count >= 8)
                Spacer()
                Toggle(L10n.t("From the middle"), isOn: $gradient.radial).toggleStyle(.checkbox).help(L10n.t("Round, from the middle outwards"))
            }.font(Signal.sans(11))
            if !gradient.radial {
                LookRow(L10n.t("Angle")) {
                    Slider(value: Binding(get: { gradient.angle }, set: { gradient.angle = $0.rounded() }), in: 0...360)
                    Text("\(Int(gradient.angle))°").font(Signal.mono(11)).frame(width: 34, alignment: .trailing)
                }
            }
        }
    }
}

/// A box's outline: which shape, and its own settings. For shapes, and for the box behind words.
struct ShapeOptions: View {
    @Binding var element: SlideElement

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            LookRow(L10n.t("Shape"), width: 70) {
                // An imported free outline stays until another shape is picked.
                Picker("", selection: Binding(get: { element.path != nil ? .free : element.shape }, set: { k in
                    guard k != .free else { return }
                    element.shape = k; element.path = nil; PathEditing.shared.end()
                })) {
                    ForEach(ShapeKind.allCases.filter { (element.kind != .text || $0 != .line) && ($0 != .free || element.path != nil || element.shape == .free) }, id: \.self) { Label(L10n.t($0.title), systemImage: $0.icon).tag($0) }
                }.labelsHidden()
            }
            if element.kind == .shape || element.path != nil {
                let on = PathEditing.shared.element == element.id
                Button { if on { PathEditing.shared.end() } else { PathEditing.shared.begin(&element) } } label: {
                    Label(on ? L10n.t("Done with the points") : L10n.t("Edit the points"), systemImage: "point.topleft.down.to.point.bottomright.curvepath")
                }
                .font(Signal.sans(11)).help(L10n.t("Move, add and remove the points of this shape on the slide"))
            }
            if element.path == nil, element.shape == .polygon || element.shape == .star {
                LookRow(element.shape == .star ? L10n.t("Points") : L10n.t("Sides"), width: 70) {
                    Stepper(value: $element.sides, in: (element.shape == .star ? 4 : 3)...24) { Text("\(element.sides)").font(Signal.mono(11)) }
                }
            }
            if element.path == nil, [.star, .arrow, .doubleArrow, .brush].contains(element.shape) {
                LookRow(element.shape == .brush ? L10n.t("Roughness") : L10n.t("Depth"), width: 70) { Slider(value: $element.depth, in: 0.05...0.95) }
            }
        }
    }
}

/// What goes on top of a plain fill: a gradient, letters cut out, how the outline is drawn.
struct FillOptions: View {
    @Binding var element: SlideElement

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if element.fill != nil {
                Toggle(L10n.t("Gradient fill"), isOn: Binding(get: { element.fillFade != nil }, set: { on in
                    element.fillFade = on ? TextGradient([element.fill ?? .black, RGBA(hex: "#4F8CFF") ?? .white], angle: 90) : nil
                })).toggleStyle(.checkbox)
                if element.fillFade != nil {
                    GradientEditor(gradient: Binding(get: { element.fillFade ?? TextGradient() }, set: { element.fillFade = $0 }), base: element.fill ?? .black)
                        .padding(.leading, 18)
                }
            }
            if element.kind == .text, element.fill != nil || element.source != nil {
                Toggle(L10n.t("Cut the words out"), isOn: $element.cutsOut).toggleStyle(.checkbox)
                    .help(L10n.t("The letters are holes in the box: what is behind shows through them"))
            }
            if element.stroke != nil && element.strokeWidth > 0 {
                LookRow(L10n.t("Outline"), width: 70) {
                    Picker("", selection: $element.strokeDash) { ForEach(StrokeDash.allCases, id: \.self) { Text(L10n.t($0.title)).tag($0) } }
                        .pickerStyle(.segmented).labelsHidden()
                }
            }
        }
    }
}

/// When an object shows: always, or only while a timer, a video, a look and so on is in some state.
struct ShowWhenEditor: View {
    @Binding var rule: ShowWhen?
    var store = Store.shared

    private func edit<T>(_ key: WritableKeyPath<ShowWhen, T>, _ other: T) -> Binding<T> {
        Binding(get: { rule?[keyPath: key] ?? other }, set: { rule?[keyPath: key] = $0 })
    }
    private func hour(_ key: WritableKeyPath<ShowWhen, Int>) -> Binding<Date> {
        Binding(get: { Calendar.current.startOfDay(for: Date()).addingTimeInterval(Double(rule?[keyPath: key] ?? 0) * 60) }, set: { d in
            let c = Calendar.current.dateComponents([.hour, .minute], from: d); rule?[keyPath: key] = (c.hour ?? 0) * 60 + (c.minute ?? 0)
        })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            LookRow(L10n.t("Shows"), width: 70) {
                Picker("", selection: Binding<ShowWhen.What?>(get: { rule?.what }, set: { w in
                    guard let w else { rule = nil; return }
                    let t = store.show.timers.first
                    var r = rule ?? ShowWhen(timerID: t?.id, timer: t?.name ?? "")
                    r.what = w
                    if !w.states.contains(r.state) { r.state = .running }
                    if w == .look, r.lookID == nil { r.lookID = store.show.looks.first?.id }
                    rule = r
                })) {
                    Text(L10n.t("Always")).tag(ShowWhen.What?.none)
                    ForEach(ShowWhen.What.allCases, id: \.self) { Text(L10n.t($0.title)).tag(ShowWhen.What?.some($0)) }
                }.labelsHidden()
                .help(L10n.t("Always, or only while a timer, the video, the sound, a look or the stream is running or stopped, or between two hours"))
            }
            if let r = rule {
                HStack {
                    switch r.what {
                    case .timer:
                        Picker("", selection: Binding(get: { r.timerID ?? store.show.timers.first { $0.name.caseInsensitiveCompare(r.timer) == .orderedSame }?.id }, set: { id in
                            rule?.timerID = id; rule?.timer = store.show.timers.first { $0.id == id }?.name ?? r.timer
                        })) {
                            if !store.show.timers.contains(where: { $0.id == r.timerID || $0.name.caseInsensitiveCompare(r.timer) == .orderedSame }) {
                                Text(r.timer.isEmpty ? L10n.t("Choose a timer") : L10n.t("\(r.timer) (missing)")).tag(r.timerID)
                            }
                            ForEach(store.show.timers) { Text($0.name).tag(Optional($0.id)) }
                        }.labelsHidden()
                    case .look:
                        Picker("", selection: edit(\.lookID, nil)) { ForEach(store.show.looks) { Text($0.name).tag(Optional($0.id)) } }.labelsHidden()
                    case .clock:
                        DatePicker("", selection: hour(\.from), displayedComponents: .hourAndMinute).labelsHidden()
                        Text(L10n.t(" to "))
                        DatePicker("", selection: hour(\.to), displayedComponents: .hourAndMinute).labelsHidden()
                    default: EmptyView()
                    }
                    if !r.what.states.isEmpty {
                        Picker("", selection: edit(\.state, .running)) { ForEach(r.what.states, id: \.self) { Text(L10n.t($0.title)).tag($0) } }.labelsHidden()
                    }
                }
                Text(r.what == .timer && store.show.timers.isEmpty ? L10n.t("There are no timers yet. Add one first.") : L10n.t("On the canvas it always shows; the screens follow the rule."))
                    .font(Signal.sans(11)).foregroundStyle(Signal.inkSubtle)
            }
        }
    }
}

/// Line metrics beyond Churchfront's own: line height, space after paragraphs, side margins, justified and small capitals.
struct ExactTextOptions: View {
    @Binding var style: TextStyle

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            LookRow(L10n.t("Line height")) {
                Slider(value: Binding(get: { style.lineHeight }, set: { style.lineHeight = ($0 * 20).rounded() / 20 }), in: 0.6...2)
                Text(String(format: "%.2f×", style.lineHeight)).font(Signal.mono(11)).frame(width: 42, alignment: .trailing)
            }
            LookRow(L10n.t("Paragraphs")) {
                Slider(value: Binding(get: { style.paragraphSpacing }, set: { style.paragraphSpacing = $0.rounded() }), in: 0...120)
                Text("\(Int(style.paragraphSpacing))").font(Signal.mono(11)).frame(width: 42, alignment: .trailing)
            }.help(L10n.t("Space after each paragraph"))
            LookRow(L10n.t("Side margins")) {
                Slider(value: Binding(get: { style.margin }, set: { style.margin = $0.rounded() }), in: 0...200)
                Text("\(Int(style.margin))").font(Signal.mono(11)).frame(width: 42, alignment: .trailing)
            }
            HStack {
                Toggle(L10n.t("Justified"), isOn: $style.justified).toggleStyle(.checkbox).help(L10n.t("Both edges straight, as in a printed Bible"))
                Toggle(L10n.t("Small capitals"), isOn: $style.smallCaps).toggleStyle(.checkbox)
            }
        }
    }
}

/// The format bar's "More": what single words can have beyond bold, color and size.
struct RunMoreEditor: View {
    var now: RunLook
    var change: (@escaping (inout RunLook) -> Void) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Caps(L10n.t("The selected words"))
            LookRow(L10n.t("Weight")) {
                Picker("", selection: Binding(get: { now.weight ?? 0 }, set: { w in change { $0.weight = w == 0 ? nil : w; $0.face = nil; if w != 0 { $0.bold = nil } } })) {
                    Text(L10n.t("As the box")).tag(0)
                    ForEach([100, 200, 300, 400, 500, 600, 700, 800, 900], id: \.self) { Text(ThemeTextInspector.weightName($0)).tag($0) }
                }.labelsHidden()
            }
            LookRow(L10n.t("Capitals")) {
                Picker("", selection: Binding(get: { now.upper.map { $0 ? 1 : 2 } ?? 0 }, set: { v in change { $0.upper = v == 0 ? nil : v == 1 } })) {
                    Text(L10n.t("As the box")).tag(0); Text(L10n.t("ALL CAPS")).tag(1); Text(L10n.t("As typed")).tag(2)
                }.labelsHidden()
            }
            LookRow(L10n.t("Paragraph")) {
                Picker("", selection: Binding(get: { now.align }, set: { a in change { $0.align = a } })) {
                    Text(L10n.t("Box")).tag(RunAlign?.none)
                    Image(systemName: "text.alignleft").tag(Optional(RunAlign.leading))
                    Image(systemName: "text.aligncenter").tag(Optional(RunAlign.center))
                    Image(systemName: "text.alignright").tag(Optional(RunAlign.trailing))
                    Image(systemName: "text.justify").tag(Optional(RunAlign.justified))
                }.pickerStyle(.segmented).labelsHidden()
            }
            LookRow(L10n.t("Spacing")) {
                Slider(value: Binding(get: { now.tracking ?? 0 }, set: { v in change { $0.tracking = abs(v) < 0.5 ? nil : v.rounded() } }), in: -10...40)
                Text("\(Int(now.tracking ?? 0))").font(Signal.mono(11)).frame(width: 28, alignment: .trailing)
            }
            HStack {
                Button(L10n.t("Raised")) { change { $0.raise = 0.33; $0.scale = 0.6 } }.help(L10n.t("As a verse number"))
                Button(L10n.t("Lowered")) { change { $0.raise = -0.15; $0.scale = 0.6 } }
                Button(L10n.t("On the line")) { change { $0.raise = nil; $0.scale = nil } }.disabled(now.raise == nil)
            }
            Toggle(L10n.t("Gradient on these words"), isOn: Binding(get: { now.gradient != nil }, set: { on in change { $0.gradient = on ? TextGradient.presets[0].gradient : nil } }))
                .toggleStyle(.checkbox)
            if let g = now.gradient {
                GradientEditor(gradient: Binding(get: { g }, set: { v in change { $0.gradient = v } }), base: now.color ?? .white).padding(.leading, 18)
            }
        }
        .controlSize(.small).font(Signal.sans(12)).padding(14).frame(width: 330)
    }
}
