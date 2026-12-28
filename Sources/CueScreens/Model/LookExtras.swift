import Foundation

// Our addition (not in Churchfront Screens): the parts of a look the church's ProPresenter slides use and the original
// has no place for: gradients with several colors (on any words, a shape or a box), free shapes, dashed outlines, boxes
// that show only while a timer runs, letters cut out of their box, and exact line metrics. Every field is optional or has
// a default, so libraries from the original keep loading and draw as before.

/// One color of a gradient and where it sits, 0 to 1.
struct GradientStop: Codable, Hashable {
    var color: RGBA
    var at: Double
}

/// A free outline in the box, in parts of its width and height (0 to 1, y down).
struct ShapePath: Codable, Hashable {
    struct Node: Codable, Hashable {
        var x: Double, y: Double
        /// The curve's handles into and out of this point; nil is a straight corner.
        var inX: Double? = nil, inY: Double? = nil, outX: Double? = nil, outY: Double? = nil
    }
    var nodes: [Node]
    var closed = true
}

enum StrokeDash: String, Codable, CaseIterable {
    case solid, dashed, dotted
    var title: String { switch self { case .solid: "Solid"; case .dashed: "Dashed"; case .dotted: "Dotted" } }
    func pattern(_ w: Double) -> [CGFloat] {
        switch self { case .solid: []; case .dashed: [w * 4, w * 2.5]; case .dotted: [0.01, w * 2] }
    }
}

/// An object that shows only while something holds: a timer in some state (the English words on the wall while "UK Lang" runs),
/// a video or a sound playing, a time of day, a look, the stream.
struct ShowWhen: Codable, Hashable {
    enum What: String, Codable, CaseIterable {
        case timer, video, audio, clock, look, stream
        var title: String {
            switch self {
            case .timer: "A timer"; case .video: "The video"; case .audio: "The sound"; case .clock: "Time of day"; case .look: "A look"; case .stream: "The stream"
            }
        }
        /// The states that make sense for it.
        var states: [State] {
            switch self { case .timer: State.allCases; case .video: [.running, .stopped, .left]; case .audio, .stream, .look: [.running, .stopped]; case .clock: [] }
        }
    }
    enum State: String, Codable, CaseIterable {
        case running, stopped, left, ended
        var title: String {
            switch self { case .running: "is running"; case .stopped: "is stopped"; case .left: "has time left"; case .ended: "has ended" }
        }
    }
    var timerID: UUID? = nil
    var timer: String = ""               // its name, for a timer brought in with another id
    var state: State = .running
    var what: What = .timer
    var lookID: UUID? = nil
    var from = 9 * 60, to = 13 * 60      // minutes of the day

    init(timerID: UUID? = nil, timer: String = "", state: State = .running) { self.timerID = timerID; self.timer = timer; self.state = state }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        timerID = try? c.decode(UUID.self, forKey: .timerID)
        timer = (try? c.decode(String.self, forKey: .timer)) ?? ""
        state = (try? c.decode(State.self, forKey: .state)) ?? .running
        what = (try? c.decode(What.self, forKey: .what)) ?? .timer
        lookID = try? c.decode(UUID.self, forKey: .lookID)
        from = (try? c.decode(Int.self, forKey: .from)) ?? 9 * 60
        to = (try? c.decode(Int.self, forKey: .to)) ?? 13 * 60
    }

    @MainActor func holds(at now: Date = Date()) -> Bool {
        func on(_ yes: Bool) -> Bool { state == .stopped ? !yes : yes }
        switch what {
        case .timer: return timerHolds(at: now)
        case .video:
            if state == .left { return (Live.shared.videoRemaining ?? 0) > 0 }
            return on(Live.shared.media?.kind == .video && MediaDeck.shared.current.player.rate > 0)
        case .audio: return on(AudioDeck.shared.playing != nil && !AudioDeck.shared.paused)
        case .stream: return on(Broadcast.shared.streaming)
        case .look: return on(lookID != nil && Store.shared.show.lookID == lookID)
        case .clock:
            let c = Calendar.current.dateComponents([.hour, .minute], from: now), m = (c.hour ?? 0) * 60 + (c.minute ?? 0)
            return from <= to ? m >= from && m < to : m >= from || m < to          // over midnight
        }
    }

    @MainActor private func timerHolds(at now: Date) -> Bool {
        let all = Store.shared.show.timers
        guard let def = all.first(where: { $0.id == timerID }) ?? all.first(where: { $0.name.caseInsensitiveCompare(timer) == .orderedSame }) else {
            return state == .stopped     // no such timer: nothing runs
        }
        let run = Live.shared.timers[def.id] ?? Live.TimerRun()
        switch state {
        case .running: return run.running
        case .stopped: return !run.running
        case .left: return Live.shared.timerValue(def, at: now) > 0
        case .ended: return def.kind != .elapsed && Live.shared.timerValue(def, at: now) <= 0
        }
    }
}

/// Where a run of words sits in its paragraph, when it differs from the box.
enum RunAlign: String, Codable, CaseIterable { case leading, center, trailing, justified }

extension HAlign {
    var run: RunAlign { switch self { case .leading: .leading; case .center: .center; case .trailing: .trailing } }
}

extension Slide {
    /// Whether anything on it comes and goes with a timer.
    var hasRules: Bool { elements.contains { $0.showWhen != nil } }

    /// Its objects in the order their words are read: ProPresenter reads from the top one down, and imported slides keep that.
    var inReadingOrder: [SlideElement] {
        elements.contains { $0.style?.exact == true } ? elements.reversed() : elements
    }

    /// The slide as it stands at `now`: objects whose timer rule doesn't hold are left out.
    @MainActor func showing(at now: Date = Date()) -> Slide {
        guard hasRules else { return self }
        var s = self
        s.elements.removeAll { e in e.showWhen.map { !$0.holds(at: now) } ?? false }
        return s
    }
}

extension SlideElement {
    /// The words for a stage display, search or a remote: an exact box keeps ProPresenter's blank lines and spaces, which only the picture needs.
    var tidyText: String {
        guard style?.exact == true else { return text }
        guard let sp = spans, sp.contains(where: { ($0.raise ?? 0) > 0 }) else { return RTF.clean(text) }
        // A raised verse number gets a space after it, since stage displays don't raise it.
        let fitted = RichText.fit(sp, to: text)
        var out = ""
        for (i, s) in fitted.enumerated() {
            out += s.text
            if (s.raise ?? 0) > 0, s.text.allSatisfy({ $0.isNumber || $0 == ":" || $0 == "-" }), i + 1 < fitted.count, fitted[i + 1].text.first?.isWhitespace == false { out += " " }
        }
        return RTF.clean(out)
    }
}
