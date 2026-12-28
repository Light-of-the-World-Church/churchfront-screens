import Foundation

// Our addition (not in Churchfront Screens): a whole slide kept as a template, as ProPresenter's themes are: several text
// boxes with their own fonts and places, shapes, a background and timer rules. A theme here styles one text box; a template
// lays out the whole slide. Applying one keeps the words and changes everything about how they look.

struct SlideTemplate: Codable, Hashable, Identifiable {
    var id = UUID()
    var name: String
    var folder: String = ""              // the ProPresenter theme it came from, or whatever the operator calls the group
    var slide: Slide

    init(id: UUID = UUID(), name: String, folder: String = "", slide: Slide) {
        self.id = id; self.name = name; self.folder = folder; self.slide = slide
    }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? c.decode(UUID.self, forKey: .id)) ?? UUID()
        name = (try? c.decode(String.self, forKey: .name)) ?? "Template"
        folder = (try? c.decode(String.self, forKey: .folder)) ?? ""
        slide = try c.decode(Slide.self, forKey: .slide)
    }

    /// The look of `slide` alone: no notes, cues, sound, chords or timing, which belong to that one slide.
    static func look(of slide: Slide) -> Slide {
        var s = Slide()
        s.elements = slide.elements
        s.background = slide.background; s.design = slide.design; s.transition = slide.transition
        return s
    }

    /// The template as its picture shows it: an empty box says "Text", so it can be seen.
    var sample: Slide {
        var s = slide
        for i in s.elements.indices where s.elements[i].kind == .text && s.elements[i].text.isEmpty { s.elements[i].text = "Text" }
        return s
    }

    /// `old` with this template's look. Its words go into the template's text boxes: by the boxes' names first, then in
    /// reading order. Words the template has no box for keep their own box, so nothing is ever lost.
    func applied(to old: Slide) -> Slide {
        var s = old
        let exactOrder = slide.elements.contains { $0.style?.exact == true }
        func live(_ e: SlideElement) -> Bool { e.text.contains("{") && e.text.contains("}") }        // {time}, {timer:…}: the template's own words
        func words(_ e: SlideElement) -> Bool { e.kind == .text && !e.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        var from = old.inReadingOrder.filter { words($0) && !live($0) }
        let wordless = from.isEmpty              // a new slide: the template's boxes come in empty, ready to type in
        let seats = slide.inReadingOrder.filter { $0.kind == .text && !live($0) }
        var seated: [UUID: SlideElement] = [:]
        for seat in seats where !seat.name.isEmpty {
            if let i = from.firstIndex(where: { $0.name.caseInsensitiveCompare(seat.name) == .orderedSame }) { seated[seat.id] = from.remove(at: i) }
        }
        // Fewer words than boxes: the boxes with the largest letters get them (one language goes to the main box).
        var open = seats.filter { seated[$0.id] == nil }
        if from.count < open.count {
            let big = Set(open.enumerated().sorted { a, b in
                let x = a.element.style?.size ?? 0, y = b.element.style?.size ?? 0
                return x != y ? x > y : a.offset < b.offset
            }.prefix(from.count).map(\.element.id))
            open.removeAll { !big.contains($0.id) }
        }
        for seat in open where !from.isEmpty { seated[seat.id] = from.removeFirst() }

        var out: [SlideElement] = []
        for e in slide.elements {
            var n = e
            n.id = UUID()
            if e.kind == .text && !live(e) {
                guard let w = seated[e.id] else {
                    if wordless { n.text = ""; n.spans = nil; out.append(n) }
                    continue                                          // with words on the slide, an empty box stays out
                }
                n.id = w.id
                n.text = w.text
                n.spans = Self.spans(w, onto: e)
            }
            out.append(n)
        }
        // What the template has no seat for: leftover words and the slide's own pictures and videos.
        let kept = old.elements.filter { e in from.contains { $0.id == e.id } || e.kind == .media || e.kind == .image }
        let have = Set(out.map(\.id))
        // On a slide of another width they keep their place in proportion.
        let wider = slide.designSize.width / old.designSize.width
        let extra = kept.filter { !have.contains($0.id) }.map { e -> SlideElement in
            var n = e; n.box.x *= wider; n.box.w *= wider
            return n
        }
        s.elements = exactOrder ? extra.filter { $0.kind == .text } + out + extra.filter { $0.kind != .text } : out + extra
        s.design = slide.design
        s.background = slide.background
        if let t = slide.transition { s.transition = t }
        return s
    }

    /// The words keep what was emphasised in them (bold, italic, underline, raised verse numbers); their colors, sizes and
    /// fonts become the template's. A look the template gives its whole text goes on all of them.
    private static func spans(_ w: SlideElement, onto e: SlideElement) -> [TextSpan]? {
        var base = RunLook()
        if let t = e.spans, let first = t.first?.look, t.allSatisfy({ $0.look == first }) { base = first }
        let old = RichText.fit(w.spans ?? [TextSpan(text: w.text)], to: w.text)
        let out = old.map { sp -> TextSpan in
            var l = base
            if sp.bold == true { l.bold = true }
            if sp.italic == true { l.italic = true }
            if sp.underline == true { l.underline = true }
            if let r = sp.raise { l.raise = r; l.scale = sp.scale }
            return TextSpan(text: sp.text, look: l)
        }
        return out.allSatisfy { $0.look.isPlain } ? nil : out
    }
}

extension Presentation {
    /// Every slide with words takes the template's look (slides that are only a picture stay as they are).
    mutating func apply(_ t: SlideTemplate, only ids: Set<UUID>? = nil) {
        for g in groups.indices {
            for i in groups[g].slides.indices {
                let s = groups[g].slides[i]
                if let ids { guard ids.contains(s.id) else { continue } }
                else { guard s.elements.contains(where: { $0.kind == .text && !$0.text.isEmpty }) else { continue } }
                groups[g].slides[i] = t.applied(to: s)
            }
        }
    }
}
