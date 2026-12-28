import SwiftUI

// Our addition (not in Churchfront Screens): any object on a slide (a shape, a picture, a video, a whole box of words) can
// come in on its own: with the slide, some seconds after it, or at one of the Next presses, one after another.

struct Arrival: Codable, Hashable {
    var effect: TextAnimation.Effect = .fade
    var duration = 0.6                   // seconds it takes
    var delay = 0.0                      // seconds after the slide, or after its Next
    var press: Int? = nil                // which Next brings it in, 1 for the first; nil comes with the slide
    var leaves = false                   // goes the same way, backwards, as the slide leaves

    init(effect: TextAnimation.Effect = .fade, duration: Double = 0.6, delay: Double = 0, press: Int? = nil, leaves: Bool = false) {
        self.effect = effect; self.duration = duration; self.delay = delay; self.press = press; self.leaves = leaves
    }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        effect = (try? c.decode(TextAnimation.Effect.self, forKey: .effect)) ?? .fade
        duration = (try? c.decode(Double.self, forKey: .duration)) ?? 0.6
        delay = (try? c.decode(Double.self, forKey: .delay)) ?? 0
        press = try? c.decode(Int.self, forKey: .press)
        leaves = (try? c.decode(Bool.self, forKey: .leaves)) ?? false
    }

    /// The effects that make sense for a whole object (a typewriter needs letters).
    static let effects: [TextAnimation.Effect] = [.fade, .rise, .drop, .slideLeft, .slideRight, .zoom, .pop, .blur, .maskReveal, .zoomBlur]

    private var motion: TextAnimation { TextAnimation(unit: .all, effect: effect, duration: duration, stagger: 0) }

    /// When it starts to come in; nil while its Next hasn't been pressed.
    func begins(_ start: Date, clicks: [Date]) -> Date? {
        guard let n = press, n > 0 else { return start.addingTimeInterval(delay) }
        return clicks.count >= n ? clicks[n - 1].addingTimeInterval(delay) : nil
    }

    func pose(at now: Date, start: Date?, clicks: [Date], end: Date?) -> TextAnimation.Pose {
        guard let start else { return TextAnimation.Pose() }
        let d = max(0.01, duration)
        var p = begins(start, clicks: clicks).map { min(1, max(0, now.timeIntervalSince($0) / d)) } ?? 0
        if leaves, let end { p = min(p, 1 - min(1, max(0, now.timeIntervalSince(end) / d))) }
        return motion.pose(progress: p, rank: 0, units: 1, t: 0)
    }

    /// When nothing moves any more, as far as is known now.
    func settles(_ start: Date, clicks: [Date]) -> Date { (begins(start, clicks: clicks) ?? start).addingTimeInterval(duration + 0.05) }
}

extension Slide {
    /// How many Next presses its objects wait for.
    var arrivalPresses: Int { elements.compactMap { $0.arrival?.press }.max() ?? 0 }
}

/// Plays an object's arrival. A slide without one costs nothing.
struct ArrivalEffect: ViewModifier {
    var arrival: Arrival?
    var size: CGSize
    @Environment(\.buildStart) private var start
    @Environment(\.buildClicks) private var clicks
    @Environment(\.buildEnd) private var end
    @Environment(\.buildNow) private var frameNow

    func body(content: Content) -> some View {
        if let a = arrival, let start {
            if let frameNow { posed(content, a.pose(at: frameNow, start: start, clicks: clicks, end: end)) }
            else {
                TimelineView(BuildSchedule(start: end ?? clicks.last ?? start, end: (end ?? a.settles(start, clicks: clicks)).addingTimeInterval(end == nil ? 0 : a.duration + 0.05))) { ctx in
                    posed(content, a.pose(at: ctx.date, start: start, clicks: clicks, end: end))
                }
            }
        } else { content }
    }

    private func posed(_ content: Content, _ p: TextAnimation.Pose) -> some View {
        let unit = 110.0                 // a pose is in letter sizes: a large line of words
        return content
            .mask { Rectangle().frame(width: max(0, (size.width + 400) * (p.reveal < 0.999 ? p.reveal : 1)), height: size.height + 400).frame(width: size.width + 400, alignment: .leading) }
            .blur(radius: p.blur * unit)
            .scaleEffect(p.scale)
            .offset(x: p.dx * unit, y: p.dy * unit)
            .opacity(p.opacity)
    }
}
