import SwiftUI

/// Letter spacing, shadow, glow, gradient and a box behind each line, laid out for a narrow column.
struct TextEffectsInspector: View {
    @Binding var style: TextStyle

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Caps(L10n.t("Effects"))
            Picker(L10n.t("Capitals"), selection: $style.capitalization) {
                ForEach(Capitalization.allCases, id: \.self) { Text(L10n.t($0.title)).tag($0) }
            }
            .disabled(style.uppercase)
            .help(style.uppercase ? L10n.t("All caps is on") : L10n.t("Title Case, Sentence case or lowercase, whatever was typed"))
            Picker(L10n.t("List"), selection: $style.list) {
                ForEach(ListStyle.allCases, id: \.self) { Text(L10n.t($0.title)).tag($0) }
            }
            .help(L10n.t("A bullet or number before each paragraph"))
            row(L10n.t("Letter spacing")) {
                Slider(value: $style.tracking, in: -10...40)
                Text("\(Int(style.tracking))").font(Signal.mono(11)).frame(width: 28, alignment: .trailing)
            }

            // Shadow
            Toggle(L10n.t("Shadow"), isOn: $style.shadow).toggleStyle(.checkbox)
            if style.shadow {
                let sh = Binding(get: { style.shadowStyle ?? TextShadow() }, set: { style.shadowStyle = $0 })
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        ColorPicker(L10n.t("Color"), selection: Binding(get: { sh.wrappedValue.color.color }, set: { sh.wrappedValue.color = RGBA($0) }))
                        Spacer()
                        Menu(L10n.t("Presets")) {
                            Button(L10n.t("Soft")) { style.shadowStyle = TextShadow() }
                            Button(L10n.t("Hard drop")) { var s = TextShadow(); s.blur = 0; s.x = 6; s.y = 6; s.color = RGBA(r: 0, g: 0, b: 0, a: 0.9); style.shadowStyle = s }
                            Button(L10n.t("Long and faint")) { var s = TextShadow(); s.blur = 30; s.y = 14; s.color = RGBA(r: 0, g: 0, b: 0, a: 0.5); style.shadowStyle = s }
                        }.fixedSize()
                    }
                    row(L10n.t("Softness")) { Slider(value: sh.blur, in: 0...60) }
                    row(L10n.t("Across")) { Slider(value: sh.x, in: -40...40) }
                    row(L10n.t("Down")) { Slider(value: sh.y, in: -40...40) }
                }
                .padding(.leading, 18)
            }

            // Glow
            Toggle(L10n.t("Glow"), isOn: Binding(get: { style.glow != nil }, set: { style.glow = $0 ? TextGlow() : nil })).toggleStyle(.checkbox)
            if let g = style.glow {
                VStack(alignment: .leading, spacing: 6) {
                    ColorPicker(L10n.t("Color"), selection: Binding(get: { g.color.color }, set: { style.glow?.color = RGBA($0) }))
                    row(L10n.t("Size")) { Slider(value: Binding(get: { g.radius }, set: { style.glow?.radius = $0 }), in: 2...60) }
                }
                .padding(.leading, 18)
            }

            // Gradient
            Toggle(L10n.t("Gradient"), isOn: Binding(get: { style.gradient != nil }, set: { style.gradient = $0 ? TextGradient() : nil })).toggleStyle(.checkbox)
            if style.gradient != nil {
                GradientEditor(gradient: Binding(get: { style.gradient ?? TextGradient() }, set: { style.gradient = $0 }), base: style.color)
                    .padding(.leading, 18)
            }

            // Scrolling
            Toggle(L10n.t("Scrolling"), isOn: Binding(get: { style.scroll != nil }, set: { style.scroll = $0 ? TextScroll() : nil }))
                .toggleStyle(.checkbox)
                .help(L10n.t("The words run through the box: a ticker across, or credits up"))
            if let sc = style.scroll {
                VStack(alignment: .leading, spacing: 6) {
                    Picker(L10n.t("Direction"), selection: Binding(get: { sc.direction }, set: { style.scroll?.direction = $0 })) {
                        ForEach(TextScroll.Direction.allCases, id: \.self) { Text(L10n.t($0.title)).tag($0) }
                    }.pickerStyle(.segmented)
                    row(L10n.t("Speed")) { Slider(value: Binding(get: { sc.speed }, set: { style.scroll?.speed = $0 }), in: 20...600) }
                    row(L10n.t("Gap")) { Slider(value: Binding(get: { sc.gap }, set: { style.scroll?.gap = $0 }), in: 0...1200) }
                }
                .padding(.leading, 18)
            }

            // Box behind each line
            Toggle(L10n.t("Box behind each line"), isOn: Binding(get: { style.lineBox != nil }, set: { style.lineBox = $0 ? LineBox() : nil }))
                .toggleStyle(.checkbox)
                .help(L10n.t("A box sized to each line of words, as captions and lower thirds use"))
            if let b = style.lineBox {
                VStack(alignment: .leading, spacing: 6) {
                    ColorPicker(L10n.t("Color"), selection: Binding(get: { b.color.color }, set: { style.lineBox?.color = RGBA($0) }))
                    row(L10n.t("Padding")) { Slider(value: Binding(get: { b.padding }, set: { style.lineBox?.padding = $0 }), in: 0...60) }
                    row(L10n.t("Corners")) { Slider(value: Binding(get: { b.radius }, set: { style.lineBox?.radius = $0 }), in: 0...40) }
                    row(L10n.t("As wide as")) {
                        Picker("", selection: Binding(get: { b.fit }, set: { style.lineBox?.fit = $0 })) {
                            ForEach(LineBox.Fit.allCases, id: \.self) { Text(L10n.t($0.title)).tag($0) }
                        }.labelsHidden()
                    }
                    row(L10n.t("Taller")) {
                        Slider(value: Binding(get: { b.taller ?? b.padding }, set: { style.lineBox?.taller = $0.rounded() }), in: -40...80)
                        if b.taller != nil { Button(L10n.t("Auto")) { style.lineBox?.taller = nil }.buttonStyle(.link) }
                    }
                    row(L10n.t("Down")) { Slider(value: Binding(get: { b.down }, set: { style.lineBox?.down = $0.rounded() }), in: -60...60) }
                    Toggle(L10n.t("Gradient"), isOn: Binding(get: { b.fade != nil }, set: { on in
                        style.lineBox?.fade = on ? TextGradient([b.color, RGBA(r: b.color.r, g: b.color.g, b: b.color.b, a: 0)], angle: 0) : nil
                    })).toggleStyle(.checkbox)
                    if b.fade != nil {
                        GradientEditor(gradient: Binding(get: { style.lineBox?.fade ?? TextGradient() }, set: { style.lineBox?.fade = $0 }), base: b.color)
                    }
                }
                .padding(.leading, 18)
            }
        }
    }

    private func row<C: View>(_ label: String, @ViewBuilder _ c: () -> C) -> some View {
        HStack {
            Text(L10n.t(label)).foregroundStyle(Signal.inkMuted).frame(width: 92, alignment: .leading)
            c()
        }
    }
}

/// How the words build when the slide goes live, and how they keep moving. Laid out in the order an
/// operator thinks about it: a ready-made build, a sentence saying what it does, then when, how, timing,
/// what happens once it is in, and leaving.
struct TextBuildInspector: View {
    @Binding var animation: TextAnimation?
    /// Plays the build on the preview above.
    var preview: (() -> Void)? = nil
    /// Hides the None choice and the title when a card around it already says them.
    var embedded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if !embedded {
                HStack {
                    Caps(L10n.t("Build"))
                    Spacer()
                    previewButton
                }
            }
            HStack {
                Menu {
                    if !embedded { Button(L10n.t("No build")) { animation = nil }; Divider() }
                    ForEach(TextAnimation.presets, id: \.0) { name, a in Button(name) { animation = a; preview?() } }
                } label: { Text(L10n.t(title)) }
                .fixedSize()
                .help(L10n.t("Ready-made builds. Pick one, then change anything below."))
                Spacer()
                if embedded { previewButton }
            }
            if let a = animation {
                let b = Binding(get: { animation ?? a }, set: { animation = $0 })
                Text(L10n.t(a.sentence)).font(Signal.bodySm).foregroundStyle(Signal.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(8).frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 6).fill(Signal.surfaceRaised))
                row(L10n.t("When")) {
                    Picker("", selection: b.start) { ForEach(TextAnimation.Start.allCases, id: \.self) { Text(L10n.t($0.title)).tag($0) } }
                        .pickerStyle(.segmented).labelsHidden()
                        .help(L10n.t("With the slide: it plays by itself. Each Next: every press of Next brings in the next piece before the slide moves on."))
                }
                row(L10n.t("Comes in")) {
                    Picker("", selection: b.unit) { ForEach(TextAnimation.Unit.allCases, id: \.self) { Text(L10n.t($0.title)).tag($0) } }.labelsHidden()
                }
                row(L10n.t("Effect")) {
                    Picker("", selection: b.effect) { ForEach(TextAnimation.Effect.allCases, id: \.self) { Text(L10n.t($0.title)).tag($0) } }.labelsHidden()
                }
                if a.unit != .all {
                    row(L10n.t("Order")) {
                        Picker("", selection: b.order) { ForEach(TextAnimation.Order.allCases, id: \.self) { Text(L10n.t($0.title)).tag($0) } }.labelsHidden()
                    }
                }
                Caps(L10n.t("Timing")).padding(.top, 4)
                seconds(a.unit == .all ? L10n.t("Takes") : L10n.t("Each piece"), b.duration, 0.05...3)
                if a.unit != .all && a.start == .withSlide { seconds(L10n.t("Between"), b.stagger, 0...1) }
                if a.start == .withSlide { seconds(L10n.t("Wait first"), b.delay, 0...5) }
                Caps(L10n.t("Once it's in")).padding(.top, 4)
                row(L10n.t("Keeps moving")) {
                    Picker("", selection: b.motion) { ForEach(TextAnimation.Motion.allCases, id: \.self) { Text(L10n.t($0.title)).tag($0) } }.labelsHidden()
                }
                if a.motion != .none {
                    Picker(L10n.t("Strength"), selection: Binding(get: { Self.nearest(a.motionStrength) }, set: { b.wrappedValue.motionStrength = $0 })) {
                        ForEach(TextAnimation.strengths, id: \.1) { Text($0.0).tag($0.1) }
                    }.pickerStyle(.segmented)
                    HStack {
                        Text(L10n.t("Speed")).foregroundStyle(Signal.inkMuted).frame(width: 92, alignment: .leading)
                        Slider(value: b.motionSpeed, in: 0.25...3)
                    }
                }
                Toggle(L10n.t("Builds out as the slide leaves"), isOn: b.buildOut).toggleStyle(.checkbox)
                    .help(L10n.t("The same build, backwards, while the next slide comes in"))
                Text(L10n.t("Plays on every screen and output. Slide thumbnails show the words finished."))
                    .font(Signal.sans(11)).foregroundStyle(Signal.inkSubtle)
            }
        }
    }

    @ViewBuilder private var previewButton: some View {
        if animation != nil, let preview {
            Button { preview() } label: { Label(L10n.t("Preview"), systemImage: "play.fill") }.font(Signal.sans(11))
                .help(L10n.t("Plays the build on the slide above"))
        }
    }

    private func row<C: View>(_ label: String, @ViewBuilder _ c: () -> C) -> some View {
        HStack {
            Text(L10n.t(label)).foregroundStyle(Signal.inkMuted).frame(width: 92, alignment: .leading)
            c()
        }
    }

    private var title: String {
        guard let a = animation else { return L10n.t("No build") }
        return TextAnimation.presets.first { $0.1 == a }?.0 ?? L10n.t("Custom")
    }

    static func nearest(_ v: Double) -> Double {
        TextAnimation.strengths.min { abs($0.1 - v) < abs($1.1 - v) }?.1 ?? 1
    }

    private func seconds(_ label: String, _ v: Binding<Double>, _ range: ClosedRange<Double>) -> some View {
        HStack {
            Text(L10n.t(label)).foregroundStyle(Signal.inkMuted).frame(width: 92, alignment: .leading)
            Slider(value: v, in: range)
            Text(String(format: L10n.t("%.2f s"), locale: AppFormat.locale, v.wrappedValue)).font(Signal.mono(11)).frame(width: 52, alignment: .trailing)
        }
    }
}

extension TextAnimation {
    /// What the build does, said plainly: "Rises in word by word as the slide goes live, then floats."
    var sentence: String {
        let verb: String
        switch effect {
        case .fade: verb = L10n.t("Fades in"); case .rise: verb = L10n.t("Rises in"); case .drop: verb = L10n.t("Drops in")
        case .slideLeft: verb = L10n.t("Slides in from the right"); case .slideRight: verb = L10n.t("Slides in from the left")
        case .zoom: verb = L10n.t("Zooms in"); case .pop: verb = L10n.t("Pops in"); case .blur: verb = L10n.t("Comes into focus")
        case .typewriter: verb = L10n.t("Types on"); case .maskReveal: verb = L10n.t("Wipes on"); case .zoomBlur: verb = L10n.t("Zooms into focus")
        }
        let pieces: String
        switch unit {
        case .character: pieces = L10n.t("letter by letter"); case .word: pieces = L10n.t("word by word")
        case .line: pieces = L10n.t("line by line"); case .all: pieces = L10n.t("all at once")
        }
        let order = unit == .all || self.order == .forward ? "" : " (\(L10n.t(self.order.title).lowercased()))"
        let when: String
        switch start {
        case .withSlide: when = delay > 0.01 ? L10n.t("\(String(format: "%.1f", delay)) s after the slide goes live") : L10n.t("as the slide goes live")
        case .onClick:
            switch unit {
            case .all: when = L10n.t("when you press Next")
            case .character: when = L10n.t("one letter each time you press Next")
            case .word: when = L10n.t("one word each time you press Next")
            case .line: when = L10n.t("one line each time you press Next")
            }
        }
        var s = start == .onClick && unit != .all ? "\(verb) \(when)\(order)" : "\(verb) \(pieces)\(order) \(when)"
        if motion != .none { s += L10n.t(", then keeps moving (\(L10n.t(motion.title).lowercased()))") }
        s += "."
        if buildOut { s += L10n.t(" Builds out as the slide leaves.") }
        return s
    }

    /// A few words for badges: "Rise, by word" or "Fade, each Next".
    var short: String {
        start == .onClick ? L10n.t("\(L10n.t(effect.title)), each Next") : "\(L10n.t(effect.title)), \(L10n.t(unit.title).lowercased())"
    }
}
