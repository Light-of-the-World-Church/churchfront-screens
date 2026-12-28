import AppKit
import SwiftUI

// Our addition (not in Churchfront Screens): drawing a free shape point by point, and changing the points of any shape.

/// Which object's points show on the canvas, or that a new shape is being drawn.
@MainActor @Observable
final class PathEditing {
    static let shared = PathEditing()
    var element: UUID? = nil
    var node: Int? = nil                 // the picked point
    var drawing = false
    /// The shape being drawn, in points of the slide.
    var draft: [ShapePath.Node] = []

    func begin(_ e: inout SlideElement) {
        if e.path == nil { e.path = ShapePath(e) }
        drawing = false; draft = []; node = nil; element = e.id
    }
    func draw() { element = nil; node = nil; draft = []; drawing = true }
    func end() { element = nil; node = nil; draft = []; drawing = false }
}

extension ShapePath {
    /// Any ready shape as points, in parts of its box.
    init(_ e: SlideElement) {
        let box = CGRect(x: 0, y: 0, width: max(1, e.box.w), height: max(1, e.box.h))
        self.init(OutlineShape(element: e).path(in: box), in: box)
        if e.shape == .line { closed = false }
    }

    /// The first outline of a drawn path.
    init(_ path: Path, in r: CGRect) {
        var n: [Node] = [], shut = false
        func at(_ p: CGPoint) -> (Double, Double) { ((p.x - r.minX) / r.width, (p.y - r.minY) / r.height) }
        path.forEach { step in
            guard !shut else { return }
            switch step {
            case .move(let to): if n.isEmpty { let p = at(to); n.append(Node(x: p.0, y: p.1)) }
            case .line(let to): let p = at(to); n.append(Node(x: p.0, y: p.1))
            case .curve(let to, let c1, let c2):
                let p = at(to), a = at(c1), b = at(c2)
                if !n.isEmpty { n[n.count - 1].outX = a.0; n[n.count - 1].outY = a.1 }
                n.append(Node(x: p.0, y: p.1, inX: b.0, inY: b.1))
            case .quadCurve(let to, let c):
                let p = at(to), q = at(c), s = n.last.map { ($0.x, $0.y) } ?? p
                if !n.isEmpty { n[n.count - 1].outX = s.0 + (q.0 - s.0) * 2 / 3; n[n.count - 1].outY = s.1 + (q.1 - s.1) * 2 / 3 }
                n.append(Node(x: p.0, y: p.1, inX: p.0 + (q.0 - p.0) * 2 / 3, inY: p.1 + (q.1 - p.1) * 2 / 3))
            case .closeSubpath: shut = true
            }
        }
        // The last point on top of the first is one point.
        if n.count > 2, let a = n.first, let b = n.last, abs(a.x - b.x) < 0.001, abs(a.y - b.y) < 0.001 {
            n[0].inX = b.inX; n[0].inY = b.inY; n.removeLast(); shut = true
        }
        self.init(nodes: n, closed: shut)
    }

    /// Straight corner to a smooth curve through its neighbours, and back.
    mutating func toggleCurve(_ i: Int) {
        guard nodes.indices.contains(i), nodes.count > 2 else { return }
        if nodes[i].inX != nil || nodes[i].outX != nil {
            nodes[i].inX = nil; nodes[i].inY = nil; nodes[i].outX = nil; nodes[i].outY = nil
            return
        }
        let n = nodes.count, a = nodes[(i - 1 + n) % n], b = nodes[(i + 1) % n], me = nodes[i]
        let vx = (b.x - a.x) / 6, vy = (b.y - a.y) / 6
        nodes[i].inX = me.x - vx; nodes[i].inY = me.y - vy
        nodes[i].outX = me.x + vx; nodes[i].outY = me.y + vy
    }

    /// The point halfway along the stretch after `i`.
    func middle(after i: Int) -> (Double, Double)? {
        guard nodes.indices.contains(i), closed || i + 1 < nodes.count, nodes.count > 1 else { return nil }
        let a = nodes[i], b = nodes[(i + 1) % nodes.count]
        guard a.outX != nil || b.inX != nil else { return ((a.x + b.x) / 2, (a.y + b.y) / 2) }
        let c1 = (a.outX ?? a.x, a.outY ?? a.y), c2 = (b.inX ?? b.x, b.inY ?? b.y)
        return ((a.x + 3 * c1.0 + 3 * c2.0 + b.x) / 8, (a.y + 3 * c1.1 + 3 * c2.1 + b.y) / 8)
    }

    /// Adds a point in the middle of a stretch without changing how it looks.
    mutating func split(after i: Int) {
        guard let m = middle(after: i) else { return }
        let j = (i + 1) % nodes.count, a = nodes[i], b = nodes[j]
        var new = Node(x: m.0, y: m.1)
        if a.outX != nil || b.inX != nil {
            func half(_ p: (Double, Double), _ q: (Double, Double)) -> (Double, Double) { ((p.0 + q.0) / 2, (p.1 + q.1) / 2) }
            let p0 = (a.x, a.y), p1 = (a.outX ?? a.x, a.outY ?? a.y), p2 = (b.inX ?? b.x, b.inY ?? b.y), p3 = (b.x, b.y)
            let q0 = half(p0, p1), q1 = half(p1, p2), q2 = half(p2, p3), r0 = half(q0, q1), r1 = half(q1, q2)
            nodes[i].outX = q0.0; nodes[i].outY = q0.1; nodes[j].inX = q2.0; nodes[j].inY = q2.1
            new.inX = r0.0; new.inY = r0.1; new.outX = r1.0; new.outY = r1.1
        }
        nodes.insert(new, at: i + 1)
    }

    mutating func remove(_ i: Int) { if nodes.count > (closed ? 3 : 2), nodes.indices.contains(i) { nodes.remove(at: i) } }

    mutating func move(_ i: Int, dx: Double, dy: Double) {
        guard nodes.indices.contains(i) else { return }
        var n = nodes[i]
        n.x += dx; n.y += dy
        n.inX = n.inX.map { $0 + dx }; n.inY = n.inY.map { $0 + dy }; n.outX = n.outX.map { $0 + dx }; n.outY = n.outY.map { $0 + dy }
        nodes[i] = n
    }
}

extension SlideElement {
    /// Makes the box fit its points again after they moved, without moving anything on the slide. A turned object keeps its box.
    mutating func refitPath() {
        guard let p = path, p.nodes.count > 1, abs(rotation) < 0.01, !flipX, !flipY else { return }
        let r = OutlineShape.free(p, in: CGRect(x: box.x, y: box.y, width: box.w, height: box.h)).boundingRect
        guard r.width > 2 || r.height > 2, r.width.isFinite, r.height.isFinite else { return }
        let new = Box(x: r.minX, y: r.minY, w: max(4, r.width), h: max(4, r.height)), old = box
        func x(_ v: Double) -> Double { (old.x + v * old.w - new.x) / new.w }
        func y(_ v: Double) -> Double { (old.y + v * old.h - new.y) / new.h }
        path?.nodes = p.nodes.map { n in
            ShapePath.Node(x: x(n.x), y: y(n.y), inX: n.inX.map(x), inY: n.inY.map(y), outX: n.outX.map(x), outY: n.outY.map(y))
        }
        box = new
    }

    /// A new free shape from points of the slide.
    init(drawn nodes: [ShapePath.Node], closed: Bool) {
        self.init(kind: .shape, box: Box(x: 0, y: 0, w: 1000, h: 1000), fill: closed ? RGBA(r: 202 / 255, g: 231 / 255, b: 249 / 255) : .clear)
        shape = .free
        path = ShapePath(nodes: nodes.map { n in
            ShapePath.Node(x: n.x / 1000, y: n.y / 1000, inX: n.inX.map { $0 / 1000 }, inY: n.inY.map { $0 / 1000 }, outX: n.outX.map { $0 / 1000 }, outY: n.outY.map { $0 / 1000 })
        }, closed: closed)
        if !closed { stroke = .white; strokeWidth = 6 }
        refitPath()
    }
}

/// The points of one object over the canvas.
struct PathPoints: View {
    @Binding var element: SlideElement
    var scale: CGFloat
    @State private var edit = PathEditing.shared
    @State private var start: ShapePath? = nil

    private func place(_ x: Double, _ y: Double) -> CGPoint {
        // As the object is drawn: flipped, then turned about the middle of its box.
        let b = element.box, k = Double(scale), a = element.rotation * .pi / 180
        let px: Double = (element.flipX ? 1 - x : x) * b.w - b.w / 2
        let py: Double = (element.flipY ? 1 - y : y) * b.h - b.h / 2
        let tx: Double = px * cos(a) - py * sin(a), ty: Double = px * sin(a) + py * cos(a)
        return CGPoint(x: (b.x + b.w / 2 + tx) * k, y: (b.y + b.h / 2 + ty) * k)
    }

    /// A move on the canvas in parts of the box.
    private func part(_ t: CGSize) -> (Double, Double) {
        let a = -element.rotation * .pi / 180, k = Double(scale)
        let x = Double(t.width) / k, y = Double(t.height) / k
        let tx: Double = x * cos(a) - y * sin(a), ty: Double = x * sin(a) + y * cos(a)
        let dx = tx / max(1, element.box.w), dy = ty / max(1, element.box.h)
        return (element.flipX ? -dx : dx, element.flipY ? -dy : dy)
    }

    var body: some View {
        let nodes = element.path?.nodes ?? []
        ZStack(alignment: .topLeading) {
            Color.clear
            ForEach(nodes.indices, id: \.self) { i in
                if let m = element.path?.middle(after: i) {
                    Button { element.path?.split(after: i); edit.node = i + 1 } label: {
                        Image(systemName: "plus.circle.fill").font(.system(size: 11)).foregroundStyle(.white, Signal.accent.opacity(0.85))
                    }
                    .buttonStyle(.plain).help(L10n.t("Add a point here")).position(place(m.0, m.1))
                }
            }
            if let i = edit.node, nodes.indices.contains(i) {
                let n = nodes[i]
                if let x = n.inX, let y = n.inY { handle(i, x, y, incoming: true) }
                if let x = n.outX, let y = n.outY { handle(i, x, y, incoming: false) }
            }
            ForEach(nodes.indices, id: \.self) { i in dot(i, nodes[i]) }
        }
    }

    private func dot(_ i: Int, _ n: ShapePath.Node) -> some View {
        let round = n.inX != nil || n.outX != nil, picked = edit.node == i, corner: CGFloat = round ? 6 : 2
        return RoundedRectangle(cornerRadius: corner).fill(picked ? Signal.accent : Color.white)
            .overlay { RoundedRectangle(cornerRadius: corner).stroke(picked ? Color.white : Signal.accent, lineWidth: 1.5) }
            .frame(width: 11, height: 11).contentShape(Rectangle().inset(by: -4))
            .gesture(moving(i))
            .contextMenu {
                Button(round ? L10n.t("Make it a corner") : L10n.t("Make it a curve")) { element.path?.toggleCurve(i); element.refitPath() }
                Button(L10n.t("Delete the point"), role: .destructive) { element.path?.remove(i); edit.node = nil; element.refitPath() }
            }
            .help(L10n.t("Drag to move. Double-click for a curve or a corner. Delete removes it."))
            .position(place(n.x, n.y))
    }

    private func moving(_ i: Int) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .named("slideCanvas")).onChanged { v in
            if start == nil { start = element.path; edit.node = i }
            guard var p = start, abs(v.translation.width) + abs(v.translation.height) > 1 else { return }
            let d = part(v.translation)
            p.move(i, dx: d.0, dy: d.1); element.path = p
        }.onEnded { v in
            start = nil
            let still = abs(v.translation.width) + abs(v.translation.height) <= 1
            if still, (NSApp.currentEvent?.clickCount ?? 1) >= 2 { element.path?.toggleCurve(i) }
            element.refitPath()
        }
    }

    private func handle(_ i: Int, _ x: Double, _ y: Double, incoming: Bool) -> some View {
        let n = element.path?.nodes[i] ?? ShapePath.Node(x: 0, y: 0), a = place(n.x, n.y), b = place(x, y)
        return ZStack(alignment: .topLeading) {
            Path { $0.move(to: a); $0.addLine(to: b) }.stroke(Signal.accent, lineWidth: 1).allowsHitTesting(false)
            Circle().fill(Signal.accent).frame(width: 9, height: 9).contentShape(Circle().inset(by: -4))
                .gesture(DragGesture(minimumDistance: 0, coordinateSpace: .named("slideCanvas")).onChanged { v in
                    if start == nil { start = element.path }
                    guard let s = start?.nodes[i], var p = start else { return }
                    let d = part(v.translation), hx = (incoming ? s.inX : s.outX) ?? s.x, hy = (incoming ? s.inY : s.outY) ?? s.y
                    let nx = hx + d.0, ny = hy + d.1
                    if incoming { p.nodes[i].inX = nx; p.nodes[i].inY = ny } else { p.nodes[i].outX = nx; p.nodes[i].outY = ny }
                    // The other side follows, so the curve stays smooth; with Option only this side moves.
                    if !NSEvent.modifierFlags.contains(.option) {
                        if incoming { p.nodes[i].outX = 2 * s.x - nx; p.nodes[i].outY = 2 * s.y - ny } else { p.nodes[i].inX = 2 * s.x - nx; p.nodes[i].inY = 2 * s.y - ny }
                    }
                    element.path = p
                }.onEnded { _ in start = nil; element.refitPath() })
                .position(b)
        }
    }
}

/// Clicks on the canvas make the points of a new shape; a drag makes a curve. The first point or Return closes it.
struct PathPen: View {
    @Binding var slide: Slide
    @Binding var selection: Set<UUID>
    var scale: CGFloat
    @State private var edit = PathEditing.shared
    @State private var pointer: CGPoint? = nil
    @State private var pressed = false

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.white.opacity(0.001)
                .gesture(DragGesture(minimumDistance: 0, coordinateSpace: .named("slideCanvas")).onChanged { v in
                    let x = v.startLocation.x / scale, y = v.startLocation.y / scale
                    if !pressed {
                        pressed = true
                        if let f = edit.draft.first, edit.draft.count > 2, hypot(f.x - x, f.y - y) * scale < 10 { finish(closed: true); return }
                        edit.draft.append(ShapePath.Node(x: x, y: y))
                    }
                    guard edit.drawing, let i = edit.draft.indices.last, abs(v.translation.width) + abs(v.translation.height) > 3 else { return }
                    let dx = v.translation.width / scale, dy = v.translation.height / scale
                    edit.draft[i].outX = x + dx; edit.draft[i].outY = y + dy; edit.draft[i].inX = x - dx; edit.draft[i].inY = y - dy
                }.onEnded { _ in pressed = false })
                .onContinuousHover(coordinateSpace: .named("slideCanvas")) { p in if case .active(let at) = p { pointer = at; NSCursor.crosshair.set() } else { pointer = nil } }
            if !edit.draft.isEmpty {
                let unit = CGRect(x: 0, y: 0, width: scale, height: scale)
                OutlineShape.free(ShapePath(nodes: edit.draft, closed: false), in: unit).stroke(Signal.accent, lineWidth: 2).allowsHitTesting(false)
                if let p = pointer, let l = edit.draft.last {
                    Path { $0.move(to: CGPoint(x: l.x * scale, y: l.y * scale)); $0.addLine(to: p) }.stroke(Signal.accent.opacity(0.6), style: StrokeStyle(lineWidth: 1, dash: [4, 3])).allowsHitTesting(false)
                }
                ForEach(edit.draft.indices, id: \.self) { i in
                    Circle().fill(i == 0 ? Signal.accent : .white).overlay(Circle().stroke(Signal.accent, lineWidth: 1.5)).frame(width: i == 0 ? 13 : 9, height: i == 0 ? 13 : 9)
                        .position(x: edit.draft[i].x * scale, y: edit.draft[i].y * scale).allowsHitTesting(false)
                }
            }
            Text(L10n.t("Click for points, drag for curves. Click the first point to close; Return leaves it open; Esc stops."))
                .font(Signal.sans(11, .semibold)).foregroundStyle(.white).padding(.horizontal, 10).padding(.vertical, 5)
                .background(Capsule().fill(.black.opacity(0.7))).padding(8).allowsHitTesting(false)
        }
    }

    func finish(closed: Bool) { Self.finish(closed: closed, slide: &slide, selection: &selection) }

    static func finish(closed: Bool, slide: inout Slide, selection: inout Set<UUID>) {
        let e = PathEditing.shared, nodes = e.draft
        e.end()
        guard nodes.count > 1 else { return }
        let new = SlideElement(drawn: nodes, closed: closed && nodes.count > 2)
        slide.elements.append(new); selection = [new.id]
    }
}
