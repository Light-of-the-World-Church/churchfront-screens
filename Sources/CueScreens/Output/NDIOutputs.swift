import Foundation
import CoreVideo
import NDIBridge

/// NDI out: every screen whose output is `.ndi` becomes an
/// NDI source named after it, from its own `FrameCompositor`, at 30 frames a
/// second. With alpha the picture keeps its transparency, so a lower third
/// screen keys straight into vMix, OBS or a TriCaster.
@MainActor
final class NDIOutputs {
    static let shared = NDIOutputs()

    /// Every NDI output's source name starts with the app's name: "Churchfront Screens Front".
    nonisolated static let prefix = "\(AppIdentity.latin) "

    private struct Config: Equatable { var name: String; var alpha: Bool; var width = 1920; var height = 1080; var stage = false }
    private final class Output {
        let config: Config, compositor: FrameCompositor, sink: NDISink
        init(config: Config, compositor: FrameCompositor, sink: NDISink) { self.config = config; self.compositor = compositor; self.sink = sink }
    }
    private var outputs: [UUID: Output] = [:]
    private(set) var running: [UUID: String] = [:]
    var lastError: String?

    func sync(screens: [ScreenConfig]) {
        var wanted: [UUID: Config] = [:]
        for s in screens where s.enabled {
            if case .ndi(let name, let alpha) = s.output { wanted[s.id] = Config(name: name.isEmpty ? s.name : name, alpha: alpha, width: s.width, height: s.height, stage: s.role == .stage) }
        }
        for (id, out) in outputs where wanted[id] != out.config {
            out.compositor.stop(); out.compositor.remove(out.sink); out.sink.close()
            outputs[id] = nil; running[id] = nil
        }
        for (id, config) in wanted where outputs[id] == nil {
            guard NDIFeed.runtime != nil, let handle = (Self.prefix + config.name).withCString({ ndi_send_open($0) }) else {
                lastError = L10n.t("NDI isn't installed on this Mac. Install the free NDI runtime from ndi.video (it comes with the NDI SDK for Apple).")
                continue
            }
            let sink = NDISink(handle: handle)
            // Ours: the screen's own size (an LED wall is not 1920 by 1080), even numbers for NDI's compression, 5120 at most.
            let k = min(1, 5120 / Double(max(config.width, config.height, 16)))
            let w = max(16, Int(Double(config.width) * k) / 2 * 2), h = max(16, Int(Double(config.height) * k) / 2 * 2), size = CGSize(width: w, height: h)
            let comp = FrameCompositor(screenID: id, width: w, height: h, frameRate: 30, keying: config.alpha,
                                       placement: w * 9 == h * 16 ? nil : .init(screen: size, region: CGRect(origin: .zero, size: size)), stage: config.stage)
            comp.add(sink)
            comp.start()
            outputs[id] = Output(config: config, compositor: comp, sink: sink)
            running[id] = "NDI · " + config.name + (config.alpha ? " · alpha" : "")
            lastError = nil
            Live.shared.log(L10n.t("NDI: sending \(config.name)"))
        }
    }

    func closeAll() {
        for (_, out) in outputs { out.compositor.stop(); out.compositor.remove(out.sink); out.sink.close() }
        outputs = [:]; running = [:]
    }
}

/// Hands compositor frames to an NDI sender.
final class NDISink: FrameSink, @unchecked Sendable {
    private let lock = NSLock()
    private var handle: UnsafeMutableRawPointer?
    /// One NDI send at a time across every output. libndi crashed once inside
    /// a send while another output was sending; a send is a few milliseconds, so this costs
    /// nothing at 30 fps.
    private static let sendLock = NSLock()
    init(handle: UnsafeMutableRawPointer) { self.handle = handle }

    /// NDI compresses every frame it is given, even the same picture again. A still screen (stage between
    /// slides, lower thirds) is sent once and then once a second, which keeps receivers connected; video, camera
    /// and transitions still go at 30 fps.
    var repeatStillEvery: Double? { 1 }

    func deliver(_ buffer: CVPixelBuffer) {
        lock.lock(); defer { lock.unlock() }
        Self.sendLock.lock(); defer { Self.sendLock.unlock() }
        guard let handle else { return }
        CVPixelBufferLockBaseAddress(buffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(buffer) else { return }
        ndi_send_frame(handle, base.assumingMemoryBound(to: UInt8.self), Int32(CVPixelBufferGetWidth(buffer)),
                       Int32(CVPixelBufferGetHeight(buffer)), Int32(CVPixelBufferGetBytesPerRow(buffer)), 30000, 1000)
    }

    func close() {
        lock.lock(); defer { lock.unlock() }
        if let handle { ndi_send_close(handle) }
        handle = nil
    }
}
