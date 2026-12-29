import AppKit
import SwiftUI

// Our addition (not in Churchfront Screens): words laid out by the Mac's own text system (TextKit), as ProPresenter does.
// Used for boxes marked `exact` (everything imported with its look) and for any look SwiftUI's Text can't draw: a gradient
// on some words, justified lines, line heights, raised words, capitals or spacing on part of a line, small capitals.
// Everything else keeps the original drawing. It draws vectors through `Canvas`, so windows, NDI and SDI outputs and
// thumbnails all get it sharp at their own size, and it plays the same builds.

extension TextStyle {
    var needsExact: Bool {
        exact || lineHeight != 1 || paragraphSpacing != 0 || justified || smallCaps || margin != 0
            || gradient?.stops != nil || gradient?.radial == true
            || lineBox.map { $0.fit != .line || $0.taller != nil || $0.down != 0 || $0.fade != nil } == true
    }
}

extension RunLook {
    var needsExact: Bool { weight != nil || face != nil || tracking != nil || raise != nil || gradient != nil || align != nil || upper != nil }
}

/// The font a box or a run asks for: the exact face while it fits, else the family's nearest weight.
enum ExactFont {
    nonisolated(unsafe) private static var found: [String: String] = [:]
    private static let lock = NSLock()

    static func font(family: String, face: String?, weight: Int, italic: Bool, size: Double) -> NSFont {
        let key = "\(family)|\(face ?? "")|\(weight)|\(italic)"
        lock.lock(); let known = found[key]; lock.unlock()
        if let n = known, let f = NSFont(name: n, size: size) { return f }
        var name: String? = nil
        if let face, let f = NSFont(name: face, size: 20), f.familyName == family,
           RTF.weight(of: f) == weight, f.fontDescriptor.symbolicTraits.contains(.italic) == italic { name = f.fontName }
        if name == nil {
            let members = NSFontManager.shared.availableMembers(ofFontFamily: family) ?? []
            let fonts = members.compactMap { ($0.first as? String).flatMap { NSFont(name: $0, size: 20) } }
            name = fonts.min { a, b in cost(a, weight, italic) < cost(b, weight, italic) }?.fontName ?? NSFont(name: family, size: 20)?.fontName
        }
        guard let n = name, let f = NSFont(name: n, size: size) else {
            return NSFont.systemFont(ofSize: size, weight: weight >= 700 ? .bold : .regular)
        }
        lock.lock(); found[key] = n; lock.unlock()
        return f
    }

    private static func cost(_ f: NSFont, _ weight: Int, _ italic: Bool) -> Int {
        let t = f.fontDescriptor.symbolicTraits
        return abs(RTF.weight(of: f) - weight) + (t.contains(.italic) == italic ? 0 : 2000)
            + (t.contains(.condensed) || t.contains(.expanded) ? 150 : 0)
    }
}

/// One laid out box of words.
final class ExactLayout {
    struct Line { var rect: CGRect; var glyphs: NSRange }
    struct Tint { var glyphs: NSRange; var gradient: TextGradient; var base: RGBA; var rect: CGRect }
    struct Mark { var rect: CGRect; var color: RGBA; var at: Int }

    let storage = NSTextStorage()
    let manager = NSLayoutManager()
    let container: NSTextContainer
    /// From the text's own place to the box's.
    private(set) var origin = CGPoint.zero
    private(set) var used = CGRect.zero
    private(set) var lines: [Line] = []
    private(set) var tints: [Tint] = []
    private(set) var marks: [Mark] = []
    /// The word, paragraph and line of each character, for builds.
    private(set) var word: [Int] = [], para: [Int] = []
    /// The outline alone, drawn behind the letters; nil when there is none.
    private(set) var outline: ExactLayout?

    init(runs: [TextSpan], style: TextStyle, size: CGSize, outlineOnly: Bool = false) {
        container = NSTextContainer(size: CGSize(width: max(1, size.width), height: 1e6))
        container.lineFragmentPadding = max(0, min(style.margin, size.width / 3))
        storage.addLayoutManager(manager)
        manager.addTextContainer(container)
        var scale = 1.0
        fill(runs, style, scale: 1, outlineOnly: outlineOnly)
        if style.shrinkToFit, size.height > 1, !fits(size) {
            var low = 0.1, high = 1.0
            for _ in 0..<9 {
                scale = (low + high) / 2
                fill(runs, style, scale: scale, outlineOnly: outlineOnly)
                if fits(size) { low = scale } else { high = scale }
            }
            scale = low
            fill(runs, style, scale: scale, outlineOnly: outlineOnly)
        }
        used = manager.usedRect(for: container)
        let spare = Double(size.height - used.height)
        let y: Double = style.vAlign == .top ? 0 : style.vAlign == .middle ? spare / 2 : spare
        origin = CGPoint(x: 0, y: y)
        measure(style, scale: scale)
        if style.outline > 0, !outlineOnly { outline = ExactLayout(runs: runs, style: style, size: size, outlineOnly: true) }
    }

    /// Fits when it is no taller than the box and no word was cut to fit its width.
    private func fits(_ size: CGSize) -> Bool {
        manager.ensureLayout(for: container)
        guard manager.usedRect(for: container).height <= size.height + 0.5 else { return false }
        let s = storage.string as NSString
        var ok = true
        manager.enumerateLineFragments(forGlyphRange: NSRange(location: 0, length: manager.numberOfGlyphs)) { _, _, _, g, stop in
            let c = self.manager.characterRange(forGlyphRange: g, actualGlyphRange: nil)
            let end = c.location + c.length
            guard c.length > 0, end < s.length else { return }
            let sep = CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "-–—/\u{2028}\u{2029}"))
            func isSep(_ i: Int) -> Bool { Unicode.Scalar(s.character(at: i)).map { sep.contains($0) } ?? false }
            if !isSep(end - 1), !isSep(end) { ok = false; stop.pointee = true }
        }
        return ok
    }

    private func fill(_ runs: [TextSpan], _ style: TextStyle, scale: Double, outlineOnly: Bool) {
        let out = NSMutableAttributedString()
        func paragraph(_ a: RunAlign?) -> NSParagraphStyle {
            let p = NSMutableParagraphStyle()
            let own = a ?? (style.justified ? RunAlign.justified : style.hAlign.run)
            p.alignment = switch own { case .leading: .left; case .center: .center; case .trailing: .right; case .justified: .justified }
            p.lineSpacing = max(0, style.lineSpacing * scale)
            p.lineHeightMultiple = style.lineHeight == 1 ? 0 : style.lineHeight
            p.paragraphSpacing = max(0, style.paragraphSpacing * scale)
            return p
        }
        for sp in runs where !sp.text.isEmpty {
            let look = sp.look
            let size = style.size * (look.scale ?? 1) * scale
            var weight = look.weight ?? style.weight
            if look.bold == true { weight = max(weight, style.weight >= 700 ? 900 : 700) } else if look.bold == false { weight = min(weight, 400) }
            let font = ExactFont.font(family: look.font ?? style.font, face: look.face ?? (look.font == nil ? style.face : nil),
                                      weight: weight, italic: look.italic ?? style.italic, size: size)
            var a: [NSAttributedString.Key: Any] = [.font: font, .paragraphStyle: paragraph(look.align)]
            let color = outlineOnly ? style.outlineColor : look.color ?? style.color
            a[.foregroundColor] = color.nsColor
            let kern = look.tracking ?? style.tracking
            if kern != 0 { a[.kern] = kern * scale }
            if look.underline == true { a[.underlineStyle] = NSUnderlineStyle.single.rawValue }
            if look.strike == true { a[.strikethroughStyle] = NSUnderlineStyle.single.rawValue }
            if let r = look.raise, r != 0 { a[.baselineOffset] = r * style.size * scale }
            if outlineOnly {
                // Drawn behind the letters, as ProPresenter does, so they keep their full weight.
                a[.strokeWidth] = style.outline * scale * 200 / size
                a[.strokeColor] = style.outlineColor.nsColor
            }
            a[.exactRun] = Box(sp)
            if style.smallCaps {
                // Small letters as smaller capitals, whatever the font has.
                var part = "", small = false
                func flush() {
                    guard !part.isEmpty else { return }
                    var b = a
                    if small { b[.font] = NSFont(descriptor: font.fontDescriptor, size: size * 0.78) ?? font }
                    out.append(NSAttributedString(string: small ? part.uppercased() : part, attributes: b)); part = ""
                }
                for ch in sp.text { if ch.isLowercase != small { flush(); small = ch.isLowercase }; part.append(ch) }
                flush()
            } else {
                out.append(NSAttributedString(string: sp.text, attributes: a))
            }
        }
        storage.setAttributedString(out)
        manager.ensureLayout(for: container)
    }

    final class Box: NSObject { let span: TextSpan; init(_ s: TextSpan) { span = s } }

    private func measure(_ style: TextStyle, scale: Double) {
        let all = NSRange(location: 0, length: manager.numberOfGlyphs)
        let spacing = style.lineSpacing * scale
        var i = 0
        manager.enumerateLineFragments(forGlyphRange: all) { _, u, _, g, _ in
            var r = u.offsetBy(dx: 0, dy: self.origin.y)
            if spacing > 0, g.location + g.length < all.length { r.size.height = max(1, r.height - spacing) }
            self.lines.append(Line(rect: r, glyphs: g)); i += 1
        }
        let whole = lines.map(\.rect).filter { $0.width > 1 }.reduce(CGRect.null) { $0.union($1) }
        storage.enumerateAttribute(.exactRun, in: NSRange(location: 0, length: storage.length)) { v, range, _ in
            guard let sp = (v as? Box)?.span else { return }
            let g = manager.glyphRange(forCharacterRange: range, actualCharacterRange: nil)
            func bounds() -> CGRect { manager.boundingRect(forGlyphRange: trimmed(g), in: container).offsetBy(dx: 0, dy: origin.y) }
            if let gr = sp.gradient {
                tints.append(Tint(glyphs: g, gradient: gr, base: sp.color ?? style.color, rect: bounds()))
            } else if let gr = style.gradient, sp.color == nil, !whole.isNull {
                tints.append(Tint(glyphs: g, gradient: gr, base: style.color, rect: whole))
            }
            if let h = sp.highlight {
                manager.enumerateEnclosingRects(forGlyphRange: g, withinSelectedGlyphRange: NSRange(location: NSNotFound, length: 0), in: container) { r, _ in
                    self.marks.append(Mark(rect: r.offsetBy(dx: 0, dy: self.origin.y), color: h, at: range.location))
                }
            }
        }
        // Words and paragraphs by character.
        let s = storage.string as NSString
        var w = -1, p = 0, inWord = false
        word.reserveCapacity(s.length); para.reserveCapacity(s.length)
        for k in 0..<s.length {
            let c = s.character(at: k)
            let space = Unicode.Scalar(c).map { CharacterSet.whitespacesAndNewlines.contains($0) } ?? false
            if space { inWord = false } else if !inWord { inWord = true; w += 1 }
            word.append(max(0, w)); para.append(p)
            if c == 10 || c == 0x2028 { p += 1 }
        }
    }

    /// The glyphs without spaces and line ends around them, so a gradient spans the words themselves.
    private func trimmed(_ g: NSRange) -> NSRange {
        let c = manager.characterRange(forGlyphRange: g, actualGlyphRange: nil)
        let s = storage.string as NSString
        var a = c.location, b = c.location + c.length
        func space(_ i: Int) -> Bool { Unicode.Scalar(s.character(at: i)).map { CharacterSet.whitespacesAndNewlines.contains($0) } ?? false }
        while a < b, space(a) { a += 1 }
        while b > a, space(b - 1) { b -= 1 }
        return a < b ? manager.glyphRange(forCharacterRange: NSRange(location: a, length: b - a), actualCharacterRange: nil) : g
    }

    func draw(_ g: NSRange, in cg: CGContext) {
        guard g.length > 0 else { return }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: cg, flipped: true)
        manager.drawGlyphs(forGlyphRange: g, at: origin)
        NSGraphicsContext.restoreGraphicsState()
    }

    // MARK: Cache

    private struct Key: Hashable { var runs: [TextSpan]; var style: TextStyle; var w: Double; var h: Double }
    nonisolated(unsafe) private static var cache: [Key: (ExactLayout, Int)] = [:]
    nonisolated(unsafe) private static var tick = 0
    private static let lock = NSRecursiveLock()

    static func of(_ runs: [TextSpan], _ style: TextStyle, _ size: CGSize) -> ExactLayout {
        lock.lock(); defer { lock.unlock() }
        var st = style
        st.animation = nil                 // a build changes how it is drawn, not how it is laid out
        let k = Key(runs: runs, style: st, w: size.width, h: size.height)
        tick += 1
        if let (l, _) = cache[k] { cache[k] = (l, tick); return l }
        let l = ExactLayout(runs: runs, style: st, size: size)
        cache[k] = (l, tick)
        if cache.count > 160 { for old in cache.sorted(by: { $0.value.1 < $1.value.1 }).prefix(40) { cache[old.key] = nil } }
        return l
    }

    /// How tall words are at a width, for scrolling them.
    static func height(_ runs: [TextSpan], _ style: TextStyle, width: Double) -> Double {
        of(runs, style, CGSize(width: width, height: 0)).used.height
    }
}

extension NSAttributedString.Key { static let exactRun = NSAttributedString.Key("local.screens.run") }

extension RGBA { var nsColor: NSColor { NSColor(srgbRed: r, green: g, blue: b, alpha: a) } }

extension TextGradient {
    /// From corner to corner at its angle, as ProPresenter and CSS draw it, whatever the shape.
    func ends(in r: CGRect) -> (CGPoint, CGPoint) {
        let a = angle * .pi / 180, dx = cos(a), dy = sin(a)
        let half = (abs(r.width * dx) + abs(r.height * dy)) / 2
        return (CGPoint(x: r.midX - dx * half, y: r.midY - dy * half), CGPoint(x: r.midX + dx * half, y: r.midY + dy * half))
    }

    func swiftGradient(over base: RGBA) -> Gradient {
        Gradient(stops: colors(over: base).map { Gradient.Stop(color: $0.color.color, location: min(1, max(0, $0.at))) })
    }

    func shading(in r: CGRect, over base: RGBA) -> GraphicsContext.Shading {
        if radial { return .radialGradient(swiftGradient(over: base), center: CGPoint(x: r.midX, y: r.midY), startRadius: 0, endRadius: max(1, hypot(r.width, r.height) / 2)) }
        let (a, b) = ends(in: r)
        return .linearGradient(swiftGradient(over: base), startPoint: a, endPoint: b)
    }

    /// For filling a shape of this size.
    func shapeStyle(over base: RGBA, size: CGSize) -> AnyShapeStyle {
        let r = CGRect(origin: .zero, size: size)
        let g = swiftGradient(over: base).colorSpace(.device)          // mixes the colors as the letters' gradient does
        if radial { return AnyShapeStyle(.radialGradient(g, center: .center, startRadius: 0, endRadius: max(1, hypot(r.width, r.height) / 2))) }
        let (a, b) = ends(in: r)
        func unit(_ p: CGPoint) -> UnitPoint { UnitPoint(x: p.x / max(1, r.width), y: p.y / max(1, r.height)) }
        return AnyShapeStyle(.linearGradient(g, startPoint: unit(a), endPoint: unit(b)))
    }
}

/// Draws an exact layout in its box, with its effects and build.
struct ExactTextView: View {
    var runs: [TextSpan]
    var style: TextStyle
    var size: CGSize
    var clock: BuildClock

    var body: some View {
        let layout = ExactLayout.of(runs, style, size)
        let m = margin(layout)
        Canvas { ctx, _ in
            ctx.translateBy(x: m, y: m)
            back(layout, &ctx)
            var front = ctx
            if let g = style.glow {
                front.addFilter(.shadow(color: g.color.color, radius: g.radius))
                front.addFilter(.shadow(color: g.color.color, radius: g.radius / 2))
            }
            if style.shadow {
                let sh = style.shadowStyle ?? TextShadow()
                front.addFilter(.shadow(color: sh.color.color, radius: sh.blur, x: sh.x, y: sh.y))
            }
            front.drawLayer { c in
                if let o = layout.outline { letters(o, &c, tinted: false) }
                letters(layout, &c, tinted: true)
            }
        }
        .frame(width: size.width + 2 * m, height: size.height + 2 * m)
        .frame(width: size.width, height: size.height)
    }

    /// Room around the box for what falls outside it: words too tall for it, a glow, a shadow, words flying in.
    private func margin(_ l: ExactLayout) -> Double {
        let sh = style.shadow ? style.shadowStyle ?? TextShadow() : nil
        var m = max(0, -l.origin.y, l.origin.y + l.used.height - size.height, l.used.width - size.width)
        m += max((sh?.blur ?? 0) * 3 + max(abs(sh?.x ?? 0), abs(sh?.y ?? 0)), (style.glow?.radius ?? 0) * 3)
        m += style.outline * 2 + style.size * 0.4
        if let b = style.lineBox { m += b.padding + (b.taller ?? 0) + abs(b.down) }
        if style.animation != nil { m += style.size * 1.5 }
        return min(m.rounded(.up), 3000)
    }

    private var still: Bool { style.animation == nil || clock.t == nil }
    private var byPara: Bool { style.animation?.start == .onClick && style.animation?.unit == .line }

    /// The unit of the build a character belongs to.
    private func unit(_ l: ExactLayout, char: Int, line: Int) -> Int {
        guard !still, let a = style.animation else { return 0 }
        switch a.unit {
        case .character: return char
        case .word: return l.word.indices.contains(char) ? l.word[char] : 0
        case .line: return byPara ? (l.para.indices.contains(char) ? l.para[char] : 0) : line
        case .all: return 0
        }
    }

    private func units(_ l: ExactLayout) -> Int {
        guard !still, let a = style.animation else { return 1 }
        switch a.unit {
        case .character: return max(1, l.storage.length)
        case .word: return (l.word.max() ?? 0) + 1
        case .line: return byPara ? (l.para.max() ?? 0) + 1 : max(1, l.lines.count)
        case .all: return 1
        }
    }

    private func pose(_ unit: Int, of n: Int) -> TextAnimation.Pose {
        guard !still, let a = style.animation else { return TextAnimation.Pose() }
        let rank = a.start == .onClick ? unit : a.rank(unit, of: n)
        return a.pose(progress: clock.progress(a, rank: rank), rank: rank, units: n, t: clock.t ?? 0)
    }

    /// What sits behind the letters: the box behind each line and highlighted words.
    private func back(_ l: ExactLayout, _ ctx: inout GraphicsContext) {
        let n = units(l), size = style.size
        if let b = style.lineBox {
            let shown = l.lines.enumerated().filter { $0.element.rect.width > 1 }
            let left = shown.map(\.element.rect.minX).min() ?? 0, right = shown.map(\.element.rect.maxX).max() ?? 0
            func rect(_ r: CGRect) -> CGRect {
                var o = r
                switch b.fit {
                case .line: break
                case .widest: o.origin.x = left; o.size.width = right - left
                case .box: o.origin.x = 0; o.size.width = self.size.width
                }
                let side = b.fit == .box ? 0 : b.padding
                return o.insetBy(dx: -side, dy: -(b.taller ?? b.padding) / 2).offsetBy(dx: 0, dy: b.down)
            }
            let whole = shown.map { rect($0.element.rect) }.reduce(CGRect.null) { $0.union($1) }
            func shade(_ c: GraphicsContext, _ p: Path) {
                c.fill(p, with: b.fade.map { $0.shading(in: whole, over: b.color) } ?? .color(b.color.color))
            }
            if still {
                var p = Path()
                for (_, line) in shown { p.addRoundedRect(in: rect(line.rect), cornerSize: CGSize(width: b.radius, height: b.radius)) }
                shade(ctx, p)
            } else {
                for (i, line) in shown {
                    let c = l.manager.characterIndexForGlyph(at: line.glyphs.location)
                    let ps = pose(unit(l, char: c, line: i), of: n)
                    guard ps.opacity > 0.001 else { continue }
                    let moves = style.animation?.unit == .line || style.animation?.unit == .all
                    var lc = ctx
                    lc.opacity = ps.opacity
                    if moves { lc.translateBy(x: ps.dx * size, y: ps.dy * size) }
                    shade(lc, Path(roundedRect: rect(line.rect), cornerRadius: b.radius))
                }
            }
        }
        for m in l.marks {
            let line = l.lines.firstIndex { $0.rect.midY > m.rect.minY && $0.rect.midY < m.rect.maxY } ?? 0
            let ps = pose(unit(l, char: m.at, line: line), of: n)
            guard ps.opacity > 0.001 else { continue }
            var c = ctx
            c.opacity = ps.opacity
            let r = m.rect.insetBy(dx: -size * 0.08, dy: -size * 0.02)
            c.fill(Path(roundedRect: r.offsetBy(dx: ps.dx * size, dy: ps.dy * size), cornerRadius: size * 0.1), with: .color(m.color.color))
        }
    }

    private func letters(_ l: ExactLayout, _ ctx: inout GraphicsContext, tinted: Bool) {
        let all = NSRange(location: 0, length: l.manager.numberOfGlyphs)
        guard all.length > 0 else { return }
        if still { paint(l, all, ctx, tinted: tinted); return }
        // The glyphs of each unit on each line, one pose for all of them.
        let n = units(l)
        for (li, line) in l.lines.enumerated() {
            var start = line.glyphs.location, current = -1
            let end = line.glyphs.location + line.glyphs.length
            func flush(_ to: Int) {
                guard current >= 0, to > start else { return }
                let g = NSRange(location: start, length: to - start), ps = pose(current, of: n)
                guard ps.opacity > 0.001, ps.reveal > 0.001 else { return }
                let r = l.manager.boundingRect(forGlyphRange: g, in: l.container).offsetBy(dx: 0, dy: l.origin.y)
                let size = style.size
                var c = ctx
                c.opacity = ps.opacity
                if ps.reveal < 0.999 { c.clip(to: Path(CGRect(x: r.minX - size, y: r.minY - size, width: size + r.width * ps.reveal, height: r.height + size * 2))) }
                c.translateBy(x: ps.dx * size, y: ps.dy * size)
                if abs(ps.scale - 1) > 0.0001 {
                    c.translateBy(x: r.midX, y: r.midY); c.scaleBy(x: ps.scale, y: ps.scale); c.translateBy(x: -r.midX, y: -r.midY)
                }
                if ps.blur > 0.001 { c.addFilter(.blur(radius: ps.blur * size)) }
                paint(l, g, c, tinted: tinted)
            }
            for g in line.glyphs.location..<end {
                let u = unit(l, char: l.manager.characterIndexForGlyph(at: g), line: li)
                if u != current { flush(g); start = g; current = u }
            }
            flush(end)
        }
    }

    /// Draws some glyphs: plain ones in their own colors, tinted runs as a gradient cut to their letters.
    private func paint(_ l: ExactLayout, _ g: NSRange, _ ctx: GraphicsContext, tinted: Bool) {
        var at = g.location
        let end = g.location + g.length
        if tinted {
            for t in l.tints.sorted(by: { $0.glyphs.location < $1.glyphs.location }) {
                let part = NSIntersectionRange(t.glyphs, g)
                guard part.length > 0 else { continue }
                if part.location > at { ctx.withCGContext { l.draw(NSRange(location: at, length: part.location - at), in: $0) } }
                var c = ctx
                c.clipToLayer { $0.withCGContext { l.draw(part, in: $0) } }
                c.fill(Path(t.rect.insetBy(dx: -style.size, dy: -style.size)), with: t.gradient.shading(in: t.rect, over: t.base))
                at = part.location + part.length
            }
        }
        if end > at { ctx.withCGContext { l.draw(NSRange(location: at, length: end - at), in: $0) } }
    }
}
