import SwiftUI

// Our addition (not in Churchfront Screens): the panels for picture effects, frosted glass and objects that come in one by one.

/// The effects on a picture or video, in the order they are done.
struct EffectsEditor: View {
    @Binding var effects: [MediaEffect]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Caps(L10n.t("Effects"))
                Spacer()
                Menu(L10n.t("Add")) {
                    ForEach(MediaEffect.Kind.groups, id: \.0) { g in
                        Section(L10n.t(g.0)) { ForEach(g.1) { k in Button(L10n.t(k.title)) { effects.append(MediaEffect(k)) } } }
                    }
                }.fixedSize().font(Signal.sans(11))
            }
            if effects.isEmpty { Text(L10n.t("None yet. Several can work together, from top to bottom.")).font(Signal.sans(11)).foregroundStyle(Signal.inkSubtle) }
            ForEachByID($effects) { $e in
                HStack(spacing: 6) {
                    Text(L10n.t(e.kind.title)).font(Signal.sans(12)).frame(width: 104, alignment: .leading).lineLimit(1)
                    if e.kind == .tint {
                        ColorPicker("", selection: Binding(get: { (e.color ?? RGBA(r: 0.25, g: 0.5, b: 1)).color }, set: { e.color = RGBA($0) })).labelsHidden()
                    }
                    Slider(value: $e.amount, in: e.kind.range).controlSize(.small)
                    Text("\(Int((e.amount * 100).rounded()))").font(Signal.mono(11)).foregroundStyle(Signal.inkMuted).frame(width: 34, alignment: .trailing)
                    Button { if let i = effects.firstIndex(where: { $0.id == e.id }), i > 0 { effects.swapAt(i, i - 1) } } label: { Image(systemName: "chevron.up") }
                        .buttonStyle(.borderless).disabled(effects.first?.id == e.id).help(L10n.t("Do it earlier"))
                    Button { let id = e.id; effects.removeAll { $0.id == id } } label: { Image(systemName: "minus.circle") }.buttonStyle(.borderless).help(L10n.t("Remove"))
                }
            }
        }
    }
}

/// Frosted glass: how much the picture behind the box is blurred.
struct GlassRow: View {
    @Binding var element: SlideElement
    var body: some View {
        LookRow(L10n.t("Blur behind"), width: 70) {
            Slider(value: Binding(get: { element.backdropBlur }, set: { v in
                element.backdropBlur = v < 1 ? 0 : v.rounded()
                // Glass is seen through a fill that lets the picture through.
                if v >= 1, let f = element.fill, f.a > 0.85 { element.fill?.a = 0.3 }
            }), in: 0...80)
            Text("\(Int(element.backdropBlur))").font(Signal.mono(11)).frame(width: 34, alignment: .trailing)
        }
        .help(L10n.t("Frosted glass: blurs the background picture or video behind this box"))
    }
}

/// How an object comes in: with the slide, or at a Next of its own.
struct ArrivalCard: View {
    @Binding var element: SlideElement
    var preview: () -> Void
    private var a: Arrival { element.arrival ?? Arrival() }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Toggle(L10n.t("Comes in on its own"), isOn: Binding(get: { element.arrival != nil }, set: { element.arrival = $0 ? Arrival() : nil })).toggleStyle(.checkbox)
                Spacer()
                if element.arrival != nil { Button { preview() } label: { Image(systemName: "play.fill") }.buttonStyle(.borderless).help(L10n.t("Preview")) }
            }
            .help(L10n.t("The whole object, with its box: with the slide, after some seconds, or at a Next press"))
            if element.arrival != nil {
                LookRow(L10n.t("How"), width: 70) {
                    Picker("", selection: Binding(get: { a.effect }, set: { element.arrival?.effect = $0 })) {
                        ForEach(Arrival.effects, id: \.self) { Text(L10n.t($0.title)).tag($0) }
                    }.labelsHidden()
                }
                LookRow(L10n.t("When"), width: 70) {
                    Picker("", selection: Binding(get: { a.press ?? 0 }, set: { element.arrival?.press = $0 == 0 ? nil : $0 })) {
                        Text(L10n.t("With the slide")).tag(0)
                        ForEach(1..<13) { n in Text(L10n.t("At Next number \(n)")).tag(n) }
                    }.labelsHidden()
                }
                row(L10n.t("Wait"), Binding(get: { a.delay }, set: { element.arrival?.delay = $0 }), 0...10)
                row(L10n.t("Takes"), Binding(get: { a.duration }, set: { element.arrival?.duration = $0 }), 0.1...4)
                Toggle(L10n.t("Leaves the same way"), isOn: Binding(get: { a.leaves }, set: { element.arrival?.leaves = $0 })).toggleStyle(.checkbox)
            }
        }
    }

    private func row(_ title: String, _ v: Binding<Double>, _ r: ClosedRange<Double>) -> some View {
        LookRow(title, width: 70) {
            Slider(value: Binding(get: { v.wrappedValue }, set: { v.wrappedValue = ($0 * 10).rounded() / 10 }), in: r)
            Text(L10n.t("\(String(format: "%.1f", v.wrappedValue)) s")).font(Signal.mono(11)).frame(width: 42, alignment: .trailing)
        }
    }
}

extension Array where Element == SlideElement {
    /// The picked objects one after another, a Next each, from the top of the slide down.
    mutating func oneByOne(_ ids: Set<UUID>) {
        let order = indices.filter { ids.contains(self[$0].id) }.sorted { (self[$0].box.y, self[$0].box.x) < (self[$1].box.y, self[$1].box.x) }
        for (n, i) in order.enumerated() { self[i].arrival = Arrival(effect: self[i].arrival?.effect ?? .fade, duration: self[i].arrival?.duration ?? 0.6, press: n + 1) }
    }
}
