import AppKit
import Foundation

// Ours (not in Churchfront Screens): a slide brought in exactly as it looks, not only its words.
//
// Field numbers read from this church's own .pro files (the pictures they were compared with come from ProPresenter's documented API):
//   Graphics element  1 uuid, 2 name, 3 bounds, 4 rotation, 5 opacity, 8 path {1 closed, 2 points {1 point, 2 in, 3 out, 4 curved},
//                     3 shape {1 kind: 1 rectangle, 8 free, 11 rounded; 2 {1 roundness}}}, 9 fill {1 color, 3 media, 4 on},
//                     10 outline {2 width, 3 color, 5 on}, 11 box shadow {2 angle, 3 offset, 4 radius, 5 color, 6 opacity, 7 on},
//                     12 feather {2 radius, 3 on}, 13 text, 14 line mask {1 on, 2 taller, 3 down, 4 fit: 0 box, 1 line, 2 widest; 5 wider}
//   Text              3 attributes {2 capitals, 13 ranges {1 {1 start, 2 end}, 2 capitals, 5 gradient {1 {2 angle, 4 colors {1, 2 at}}}}},
//                     4 shadow (as 11), 5 rtf, 6 vertical place (0 top, 1 middle, 2 bottom), 7 scaling (missing: none)
//   Links on an element  6 {9 {2 {2 {1 {1 timer id}, 2 name, 3 when: 2 running}}}, 3 {2 timer name}}
//   Slide             4 draws its color, 5 color
enum ProPresenterLook {
    static func elements(from base: PBMessage, sx: Double, sy: Double, slide size: CGSize, media: MediaResolver) -> [SlideElement] {
        // ProPresenter lists the top one first; here the last is on top.
        base.messages(1).compactMap { element($0, sx: sx, sy: sy, slide: size, media: media) }.reversed()
    }

    static func background(of base: PBMessage?) -> RGBA? {
        guard let base, base.bool(4) == true else { return nil }
        return color(base.message(5)) ?? .black
    }

    private static func element(_ e: PBMessage, sx: Double, sy: Double, slide: CGSize, media: MediaResolver) -> SlideElement? {
        guard let g = e.message(1) else { return nil }
        let scale = min(sx, sy)
        let b = g.message(3)
        let w = b?.message(2)?.double(1) ?? 0, h = b?.message(2)?.double(2) ?? 0
        var out = SlideElement(kind: .text, box: Box(x: (b?.message(1)?.double(1) ?? 0) * sx, y: (b?.message(1)?.double(2) ?? 0) * sy,
                                                     w: (w > 0 ? w : slide.width) * sx, h: (h > 0 ? h : slide.height) * sy))
        out.name = g.string(2) ?? ""
        out.opacity = min(1, max(0, g.double(5) ?? 0))           // proto3 leaves a 0 out
        let turn = (g.double(4) ?? 0).truncatingRemainder(dividingBy: 360)
        out.rotation = turn > 180 ? turn - 360 : turn < -180 ? turn + 360 : turn

        // Outline
        if let p = g.message(8) {
            let nodes = p.messages(2)
            func xy(_ m: PBMessage?) -> (Double, Double) { (m?.double(1) ?? 0, m?.double(2) ?? 0) }
            switch p.message(3)?.int(1) ?? 0 {
            case 11:
                out.cornerRadius = (p.message(3)?.message(2)?.double(1) ?? 0) * min(out.box.w, out.box.h)
            case 8 where nodes.count > 2 && !isBox(nodes.map { xy($0.message(1)) }):
                out.path = ShapePath(nodes: nodes.map { n in
                    let at = xy(n.message(1))
                    var node = ShapePath.Node(x: at.0, y: at.1)
                    if n.bool(4) == true {
                        let i = xy(n.message(2)), o = xy(n.message(3))
                        node.inX = i.0; node.inY = i.1; node.outX = o.0; node.outY = o.1
                    }
                    return node
                }, closed: p.bool(1) ?? false)
                out.shape = .free
            default: break
            }
        }

        // Fill, outline, shadow, soft edges
        var picture: MediaRef? = nil
        if let f = g.message(9), f.bool(4) == true {
            if let m = f.message(3) { picture = media.resolve(media: m) } else { out.fill = color(f.message(1)) ?? .black }
        }
        if let s = g.message(10), s.bool(5) == true, let width = s.double(2), width > 0 {
            out.stroke = color(s.message(3)) ?? .white; out.strokeWidth = width * scale
        }
        if let s = g.message(11), s.bool(7) == true { out.dropShadow = shadow(s, scale) }
        if let f = g.message(12), f.bool(3) == true { out.feather = max(0, (f.double(2) ?? 0) * scale) }

        // Shows only while a timer runs
        for link in e.messages(6) {
            guard let v = link.message(9)?.message(2)?.message(2) else { continue }
            var rule = ShowWhen()
            rule.timerID = v.message(1)?.string(1).flatMap(UUID.init(uuidString:))
            rule.timer = v.string(2) ?? ""
            switch v.int(3) ?? 0 { case 0: rule.state = .left; case 1: rule.state = .ended; case 2: rule.state = .running; default: rule.state = .stopped }
            out.showWhen = rule
        }

        // Words
        let t = g.message(13)
        let rtf = t?.data(5)
        let attributed = rtf.flatMap { RTF.attributed($0) }
        let raw = attributed?.string ?? rtf.map { RTF.plainText($0) } ?? ""
        let timer = e.messages(6).compactMap { $0.message(3)?.string(2) }.first
        guard timer != nil || !raw.trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: "\u{200B}\u{FFFC}"))).isEmpty else {
            // No words: a picture, a shape, or nothing at all.
            if let m = picture {
                if out.path == nil, out.cornerRadius == 0 { out.kind = .media; out.media = m } else { out.kind = .shape; out.source = .media(m); out.fill = .clear }
                return out
            }
            guard out.fill != nil || out.stroke != nil else {
                // In a theme, an empty box is the place the words go.
                guard keepsEmptyBoxes, var style = t.flatMap({ RTF.style(own($0), scale: scale, exact: true) }) else { return nil }
                finish(&style, t, scale)
                out.text = ""; out.style = style
                return out
            }
            out.kind = .shape
            if out.fill == nil { out.fill = .clear }
            return out
        }
        if let m = picture { out.source = .media(m) }
        var style = attributed.flatMap { RTF.style($0, scale: scale, exact: true) } ?? TextStyle()
        finish(&style, t, scale)
        if let m = g.message(14), m.bool(1) == true, let fill = out.fill {
            var box = LineBox()
            box.color = fill; box.radius = 0
            box.fit = switch m.int(4) ?? 0 { case 1: .line; case 2: .widest; default: .box }
            box.taller = (m.double(2) ?? 0) * scale; box.down = (m.double(3) ?? 0) * scale
            box.padding = (m.double(5) ?? 0) * scale / 2
            style.lineBox = box; out.fill = nil; out.path = nil; out.shape = .rectangle
        }
        if let timer {
            out.text = "{timer:\(timer)}"
        } else if let a = attributed {
            let (text, spans) = words(a, ranges: t?.message(3)?.messages(13) ?? [], base: style, scale: scale)
            out.text = text; out.spans = spans
        } else {
            out.text = raw
        }
        out.style = style
        return out
    }

    /// Themes only: a box with no words is kept, as the place words go.
    nonisolated(unsafe) static var keepsEmptyBoxes = false

    /// What a box says about its words besides their own runs.
    private static func finish(_ style: inout TextStyle, _ t: PBMessage?, _ scale: Double) {
        style.exact = true
        style.margin = 5 * scale              // what the Mac's text system keeps free, seen in ProPresenter's own pictures
        style.shrinkToFit = (t?.int(7) ?? 0) != 0
        style.vAlign = switch t?.int(6) ?? 0 { case 0: .top; case 2: .bottom; default: .middle }
        let caps = t?.message(3)?.int(2) ?? 0
        style.uppercase = caps == 1; style.smallCaps = caps == 2; if caps == 3 { style.capitalization = .title }
        if let s = t?.message(4), s.bool(7) == true { style.shadow = true; style.shadowStyle = shadow(s, scale) }
    }

    /// A letter with the look a box gives words typed in it (attributes 1 font, 3 color, 6 paragraph {1 alignment, 5 line
    /// height, 8 spacing}, 7 letter spacing, 11 and 12 outline; checked against the words of our own slides).
    private static func own(_ t: PBMessage) -> NSAttributedString {
        guard let a = t.message(3), let f = a.message(1), let size = f.double(2), size > 0 else { return NSAttributedString() }
        let face = f.string(1) ?? "", family = f.string(9) ?? ""
        let font = NSFont(name: face, size: size) ?? NSFont(descriptor: NSFontDescriptor(fontAttributes: [.family: family]), size: size) ?? .systemFont(ofSize: size)
        let p = NSMutableParagraphStyle()
        p.alignment = switch a.message(6)?.int(1) ?? 0 { case 1: .right; case 2: .center; case 3: .justified; default: .left }
        if let m = a.message(6)?.double(5), m > 0, m != 1 { p.lineHeightMultiple = m }
        p.lineSpacing = a.message(6)?.double(8) ?? 0
        var at: [NSAttributedString.Key: Any] = [.font: font, .paragraphStyle: p, .foregroundColor: (color(a.message(3)) ?? .white).nsColor]
        if let k = a.double(7), k != 0 { at[.kern] = NSNumber(value: k) }
        if let w = a.double(11), w != 0 { at[.strokeWidth] = NSNumber(value: w); at[.strokeColor] = (color(a.message(12)) ?? .black).nsColor }
        return NSAttributedString(string: "A", attributes: at)
    }

    private static func isBox(_ p: [(Double, Double)]) -> Bool {
        p.count == 4 && p.allSatisfy { ($0.0 < 0.001 || $0.0 > 0.999) && ($0.1 < 0.001 || $0.1 > 0.999) }
    }

    static func color(_ c: PBMessage?) -> RGBA? {
        guard let c else { return nil }
        let v = [1, 2, 3, 4].map { min(1, max(0, c.double($0) ?? 0)) }
        return RGBA(r: v[0], g: v[1], b: v[2], a: v[3])
    }

    /// ProPresenter's angle runs against the clock with y up; its radius is twice SwiftUI's.
    static func shadow(_ s: PBMessage, _ scale: Double) -> TextShadow {
        var out = TextShadow()
        var c = color(s.message(5)) ?? .black
        c.a *= min(1, max(0, s.double(6) ?? 0))
        let a = (s.double(2) ?? 0) * .pi / 180, off = (s.double(3) ?? 0) * scale
        out.color = c; out.blur = (s.double(4) ?? 0) * scale / 2
        out.x = cos(a) * off; out.y = -sin(a) * off
        return out
    }

    /// The words as typed (their blank lines and spaces place them on the slide), and each run that differs from the box.
    private static func words(_ a: NSAttributedString, ranges: [PBMessage], base: TextStyle, scale: Double) -> (String, [TextSpan]?) {
        let s = a.string as NSString
        var looks = [RunLook](repeating: RunLook(), count: s.length)
        let justified = base.justified
        a.enumerateAttributes(in: NSRange(location: 0, length: s.length)) { at, r, _ in
            var l = RunLook()
            if let f = at[.font] as? NSFont {
                let family = f.familyName ?? f.fontName, size = Double(f.pointSize) * scale
                if family != base.font || f.fontName != base.face { l.face = f.fontName; l.font = family; l.weight = RTF.weight(of: f); l.italic = f.fontDescriptor.symbolicTraits.contains(.italic) }
                if abs(size - base.size) > 0.05 { l.scale = size / base.size }
            }
            if let c = (at[.foregroundColor] as? NSColor)?.usingColorSpace(.sRGB) {
                let own = RGBA(r: Double(c.redComponent), g: Double(c.greenComponent), b: Double(c.blueComponent), a: Double(c.alphaComponent))
                if own != base.color { l.color = own }
            } else if base.color != .black { l.color = .black }
            let kern = ((at[.kern] as? NSNumber)?.doubleValue ?? 0) * scale
            if abs(kern - base.tracking) > 0.01 { l.tracking = kern }
            if ((at[.underlineStyle] as? NSNumber)?.intValue ?? 0) != 0 { l.underline = true }
            if ((at[.strikethroughStyle] as? NSNumber)?.intValue ?? 0) != 0 { l.strike = true }
            if let h = (at[.backgroundColor] as? NSColor)?.usingColorSpace(.sRGB), h.alphaComponent > 0 {
                l.highlight = RGBA(r: Double(h.redComponent), g: Double(h.greenComponent), b: Double(h.blueComponent), a: Double(h.alphaComponent))
            }
            let lift = RTF.lift(at) * scale
            if abs(lift) > 0.01 { l.raise = lift / base.size }
            if let p = at[.paragraphStyle] as? NSParagraphStyle {
                let own = RTF.align(p), box = justified ? RunAlign.justified : base.hAlign.run
                if own != box { l.align = own }
            }
            for i in r.location..<(r.location + r.length) { looks[i] = l }
        }
        let caps = base.uppercase || base.smallCaps || base.capitalization != .asTyped
        for m in ranges {
            let from = max(0, m.message(1)?.int(1) ?? 0), to = min(s.length, m.message(1)?.int(2) ?? 0)
            guard from < to else { continue }
            if m.has(2) { let on = (m.int(2) ?? 0) == 1; if on != caps { for i in from..<to { looks[i].upper = on } } }
            if let g = m.message(5)?.message(1) {
                var out = TextGradient()
                out.angle = -(g.double(2) ?? 0)
                let colors = g.messages(4), at = colors.map { $0.double(2) ?? 0 }
                let spread = Set(at).count > 1       // all in one place: spread evenly, as ProPresenter draws them
                out.stops = colors.enumerated().compactMap { i, c in
                    color(c.message(1)).map { GradientStop(color: $0, at: spread ? at[i] : colors.count > 1 ? Double(i) / Double(colors.count - 1) : 0) }
                }
                out.angle = (out.angle.truncatingRemainder(dividingBy: 360) + 360).truncatingRemainder(dividingBy: 360)
                if (out.stops?.count ?? 0) > 1 { for i in from..<to { looks[i].gradient = out } }
            }
        }
        // One kind of line end; ProPresenter's soft one stays only where lines are stretched to both edges.
        var units: [UInt16] = [], kept: [RunLook] = []
        for i in 0..<s.length {
            var c = s.character(at: i)
            switch c {
            case 0xFFFC, 0x200B, 0x200C, 0x200D, 0xFEFF: continue
            case 10 where i > 0 && s.character(at: i - 1) == 13: continue
            case 13, 0x2029: c = 10
            case 0x2028 where !(justified || looks[i].align == .justified): c = 10
            default: break
            }
            units.append(c); kept.append(looks[i])
        }
        let text = String(utf16CodeUnits: units, count: units.count)
        return (text, RichText.spans(text, looks: kept))
    }

    /// How a picture (5) or video (6) fills the screen, and its color effect: media {5 or 6 {1 {1 scaling: 0 fit, 1 fill, 2 stretch,
    /// 12 effects {2 on, 3 name, 7 {1 setting, 4 {1 value}}}}}}. Nil when it is only a plain fill.
    static func adjust(_ media: PBMessage?) -> MediaAdjust? {
        guard let d = (media?.message(5) ?? media?.message(6))?.message(1) else { return nil }
        var a = MediaAdjust()
        a.scaling = switch d.int(1) ?? 0 { case 1: .fill; case 2: .stretch; default: .fit }
        for e in d.messages(12) where e.bool(2) == true {
            let known = a
            var strength: Double? = nil
            for p in e.messages(7) {
                guard let v = p.message(4) else { continue }
                switch p.string(1) {
                case "Brightness": a.brightness = v.double(1) ?? 0
                case "Contrast": a.contrast = v.double(1) ?? 0
                case "Saturation": a.saturation = v.double(1) ?? 0
                case "Blur", "Radius", "Blur Amount": a.blur = max(a.blur, v.double(1) ?? 0); strength = strength ?? v.double(1)
                default: strength = strength ?? v.double(1)
                }
            }
            if a == known || strength != nil, let name = e.string(3), let more = MediaEffect.named(name, strength) { a.blur = known.blur; a.effects.append(more) }
        }
        a.asSeen = a.needsFilter
        return a == MediaAdjust() ? nil : a
    }

    /// The change to this slide or presentation. Kinds the app has no match for become a dissolve of the same length.
    static func transition(_ m: PBMessage?) -> Transition? {
        guard let m, let seconds = m.double(1), let e = m.message(3) else { return nil }
        let name = "\(e.string(6) ?? "") \(e.string(5) ?? e.string(3) ?? "")".lowercased()
        let kind: Transition.Kind = name.contains("wipe") ? .wipe : name.contains("push") ? .push : name.contains("cover") || name.contains("slide") ? .cover
            : name.contains("zoom") ? .zoom : name.contains("cut") ? .cut : name.contains("burn") ? .burn : .dissolve
        return Transition(kind: kind, duration: min(10, max(0, seconds)), direction: .right)
    }
}

extension MediaResolver {
    /// The file a fill's media message names.
    func resolve(media: PBMessage) -> MediaRef? { file(media.message(2)) }
}
