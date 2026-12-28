import SwiftUI

// Our addition (not in Churchfront Screens): more shapes, free outlines, gradients and dashes for shapes and for the box behind words.

/// An element's outline in its box: a free path when it has one, else its shape.
struct OutlineShape: Shape {
    var element: SlideElement
    var inset: Double = 0

    /// Rectangles and ellipses keep their stroke inside the box, as the original draws them.
    static func insets(_ e: SlideElement) -> Bool { e.path == nil && (e.shape == .rectangle || e.shape == .ellipse) }

    func path(in full: CGRect) -> Path {
        let r = full.insetBy(dx: inset, dy: inset)
        if let p = element.path, p.nodes.count > 1 { return Self.free(p, in: r) }
        func at(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: r.minX + r.width * x, y: r.minY + r.height * y) }
        func poly(_ pts: [CGPoint]) -> Path { Path { p in p.addLines(pts); p.closeSubpath() } }
        let d = min(1, max(0, element.depth))
        switch element.shape {
        case .rectangle, .free: return Path(roundedRect: r, cornerRadius: min(max(0, element.cornerRadius - inset), min(r.width, r.height) / 2))
        case .ellipse: return Path(ellipseIn: r)
        case .line: return LineShape().path(in: r)
        case .triangle: return poly([at(0.5, 0), at(1, 1), at(0, 1)])
        case .rightTriangle: return poly([at(0, 0), at(1, 1), at(0, 1)])
        case .rhombus: return poly([at(0.5, 0), at(1, 0.5), at(0.5, 1), at(0, 0.5)])
        case .polygon: return poly(Self.ring(max(3, element.sides)).map { at($0.0, $0.1) })
        case .star:
            let n = max(3, element.sides), outer = Self.ring(n), k = 1 - d * 0.85
            return poly((0..<n).flatMap { i -> [CGPoint] in
                let a = -Double.pi / 2 + (Double(i) + 0.5) * 2 * .pi / Double(n)
                return [at(outer[i].0, outer[i].1), at(0.5 + cos(a) * 0.5 * k, 0.5 + sin(a) * 0.5 * k)]
            })
        case .arrow:
            let head = min(r.width, r.height * (0.3 + d)) / max(1, r.width)
            return poly([at(0, 0.27), at(1 - head, 0.27), at(1 - head, 0), at(1, 0.5), at(1 - head, 1), at(1 - head, 0.73), at(0, 0.73)])
        case .doubleArrow:
            let head = min(r.width / 2, r.height * (0.3 + d)) / max(1, r.width)
            return poly([at(0, 0.5), at(head, 0), at(head, 0.27), at(1 - head, 0.27), at(1 - head, 0), at(1, 0.5),
                         at(1 - head, 1), at(1 - head, 0.73), at(head, 0.73), at(head, 1)])
        case .brush: return Self.brush(in: r, depth: d, seed: element.sides)
        }
    }

    /// Points around the box, the first at the top.
    private static func ring(_ n: Int) -> [(Double, Double)] {
        (0..<n).map { i in let a = -Double.pi / 2 + Double(i) * 2 * .pi / Double(n); return (0.5 + cos(a) / 2, 0.5 + sin(a) / 2) }
    }

    static func free(_ s: ShapePath, in r: CGRect) -> Path {
        func at(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: r.minX + r.width * x, y: r.minY + r.height * y) }
        return Path { p in
            let n = s.nodes
            p.move(to: at(n[0].x, n[0].y))
            func go(_ a: ShapePath.Node, _ b: ShapePath.Node) {
                if a.outX != nil || b.inX != nil {
                    p.addCurve(to: at(b.x, b.y), control1: at(a.outX ?? a.x, a.outY ?? a.y), control2: at(b.inX ?? b.x, b.inY ?? b.y))
                } else { p.addLine(to: at(b.x, b.y)) }
            }
            for i in 1..<n.count { go(n[i - 1], n[i]) }
            if s.closed { go(n[n.count - 1], n[0]); p.closeSubpath() }
        }
    }

    /// A strip with torn ends, like a stroke of a dry brush: the same `seed` always tears the same way.
    static func brush(in r: CGRect, depth: Double, seed: Int) -> Path {
        var state = UInt64(truncatingIfNeeded: seed &* 7919 &+ 104_729)
        func random() -> Double {
            state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return Double((state >> 33) & 0xFFFFFF) / Double(0xFFFFFF)
        }
        let bite = min(r.width * 0.2, r.height * (0.05 + 0.4 * depth)), wave = r.height * 0.03 * (0.4 + depth)
        let rows = 13, columns = 24
        var pts: [CGPoint] = []
        for i in 0...columns { pts.append(CGPoint(x: r.minX + bite + (r.width - 2 * bite) * Double(i) / Double(columns), y: r.minY + wave * random())) }
        for i in 0..<rows {
            let y = r.minY + r.height * (Double(i) + 0.5) / Double(rows)
            pts.append(CGPoint(x: r.maxX - bite * (i % 2 == 0 ? random() * 0.45 : 0.55 + random() * 0.45), y: y))
        }
        for i in (0...columns).reversed() { pts.append(CGPoint(x: r.minX + bite + (r.width - 2 * bite) * Double(i) / Double(columns), y: r.maxY - wave * random())) }
        for i in (0..<rows).reversed() {
            let y = r.minY + r.height * (Double(i) + 0.5) / Double(rows)
            pts.append(CGPoint(x: r.minX + bite * (i % 2 == 0 ? random() * 0.45 : 0.55 + random() * 0.45), y: y))
        }
        return Path { p in p.addLines(pts); p.closeSubpath() }
    }
}

extension SlideElement {
    /// Whether its outline, fill or stroke needs our drawing rather than the original's.
    var drawsOwnOutline: Bool {
        path != nil || fillFade != nil || strokeDash != .solid || (kind == .text && shape != .rectangle)
            || (kind == .shape && ![.rectangle, .ellipse, .triangle, .line].contains(shape))
    }

    func fillStyle(_ base: RGBA, size: CGSize) -> AnyShapeStyle {
        fillFade?.shapeStyle(over: base, size: size) ?? AnyShapeStyle(base.color)
    }

    var strokeStyle: StrokeStyle {
        StrokeStyle(lineWidth: strokeWidth, lineCap: strokeDash == .dotted ? .round : .butt, lineJoin: .round, dash: strokeDash.pattern(strokeWidth))
    }
}

/// The fill and outline of a box or shape.
struct OutlineView: View {
    var element: SlideElement
    var fill: RGBA?
    var stroke: RGBA?
    var size: CGSize

    var body: some View {
        ZStack {
            if let fill, element.shape != .line || element.path != nil { OutlineShape(element: element).fill(element.fillStyle(fill, size: size)) }
            if let stroke, element.strokeWidth > 0 {
                OutlineShape(element: element, inset: OutlineShape.insets(element) ? element.strokeWidth / 2 : 0)
                    .stroke(stroke.color, style: element.strokeStyle)
            }
        }
    }
}
