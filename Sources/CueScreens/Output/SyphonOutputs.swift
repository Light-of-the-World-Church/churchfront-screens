import Foundation
import AppKit
import CoreVideo
import SyphonBridge

/// Our addition (not in Churchfront Screens): Syphon out. A screen whose output is `.syphon` is a picture any program on this Mac
/// can take without a cable or the network (OBS, Resolume, ProPresenter and others), at the screen's own size.
@MainActor
final class SyphonOutputs {
    static let shared = SyphonOutputs()

    private struct Config: Equatable { var name: String; var alpha: Bool; var width: Int; var height: Int; var stage: Bool }
    private final class Output {
        let config: Config, compositor: FrameCompositor, sink: SyphonSink
        init(config: Config, compositor: FrameCompositor, sink: SyphonSink) { self.config = config; self.compositor = compositor; self.sink = sink }
    }
    private var outputs: [UUID: Output] = [:]
    private(set) var running: [UUID: String] = [:]
    var lastError: String?

    #if DEBUG
    /// How each screen's frames keep their time (the long test).
    func measure() -> [UUID: FrameCompositor.Pace] { outputs.mapValues { o in let p = o.compositor.pace ?? .init(); o.compositor.pace = p; return p } }
    #endif

    /// Whether a program is taking this screen's picture now.
    func taken(_ id: UUID) -> Bool { outputs[id]?.sink.taken ?? false }

    func sync(screens: [ScreenConfig]) {
        var wanted: [UUID: Config] = [:]
        for s in screens where s.enabled {
            if case .syphon(let name, let alpha) = s.output {
                wanted[s.id] = Config(name: name.isEmpty ? s.name : name, alpha: alpha, width: s.width, height: s.height, stage: s.role == .stage)
            }
        }
        for (id, out) in outputs where wanted[id] != out.config { drop(id, out) }
        for (id, config) in wanted where outputs[id] == nil {
            guard let server = syphon_open(config.name) else {
                lastError = L10n.t("Syphon didn't start for \(config.name)"); Live.shared.log(lastError!)
                continue
            }
            let sink = SyphonSink(server: server)
            let w = min(8192, max(16, config.width)), h = min(8192, max(16, config.height)), size = CGSize(width: w, height: h)
            let comp = FrameCompositor(screenID: id, width: w, height: h, frameRate: 30, keying: config.alpha,
                                       placement: w * 9 == h * 16 ? nil : .init(screen: size, region: CGRect(origin: .zero, size: size)), stage: config.stage)
            comp.add(sink); comp.start()
            outputs[id] = Output(config: config, compositor: comp, sink: sink)
            running[id] = "Syphon · " + config.name; lastError = nil
            Live.shared.log(L10n.t("Syphon: \(config.name) is there for the programs on this Mac"))
        }
    }

    private func drop(_ id: UUID, _ out: Output) {
        out.compositor.stop(); out.compositor.remove(out.sink); out.sink.close()
        outputs[id] = nil; running[id] = nil
    }
    func closeAll() { for (id, out) in outputs { drop(id, out) } }
}

/// Hands compositor frames to a Syphon server. Nothing is copied while no program takes the picture.
final class SyphonSink: FrameSink, @unchecked Sendable {
    private let lock = NSLock()
    private var server: UnsafeMutableRawPointer?
    private var had = false
    init(server: UnsafeMutableRawPointer) { self.server = server }

    /// A still picture once a second, so a program that has just been opened gets it at once; moving ones at 30 a second.
    var repeatStillEvery: Double? { 1 }

    var taken: Bool { lock.lock(); defer { lock.unlock() }; return server.map { syphon_has_clients($0) } ?? false }

    func deliver(_ buffer: CVPixelBuffer) {
        lock.lock(); defer { lock.unlock() }
        guard let server else { return }
        // The first frame always goes in, so the picture has its size before anyone asks.
        guard !had || syphon_has_clients(server) else { return }
        had = syphon_send(server, buffer, false) || had
    }

    func close() {
        lock.lock(); let s = server; server = nil; lock.unlock()
        if let s { syphon_close(s) }
    }
}
