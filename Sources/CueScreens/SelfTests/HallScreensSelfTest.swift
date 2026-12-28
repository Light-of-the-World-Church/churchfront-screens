// Our addition (not in Churchfront Screens): drives the app with its own tools and saves what every screen would show, at
// the screen's own size, without opening a window or an output. Debug builds only.
#if DEBUG
import AppKit
import CoreImage
import Foundation
import SwiftUI

/// CUESCREENS_HALLTEST=<plan.json> on a test library (CUESCREENS_LIBRARY). The plan:
/// {"out": folder, "width": 1600, "steps": [{"name": "song", "calls": [["live", {"command": "..."}]], "wait": 1.2, "shot": true}]}
/// Writes <name>-<screen>.png for each step and report.json (each call's answer, milliseconds per frame), then quits.
@MainActor
enum HallScreensSelfTest {
    static func runIfAsked() {
        guard let path = ProcessInfo.processInfo.environment["CUESCREENS_HALLTEST"],
              let d = FileManager.default.contents(atPath: path),
              let plan = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
              let out = plan["out"] as? String else { return }
        if let looks = plan["looks"] as? [[String: Any]] { Task { @MainActor in await shoot(looks, plan: plan, out: URL(fileURLWithPath: out)) }; return }
        if plan["checks"] as? Bool == true { Task { @MainActor in await LooksSelfTest.run(out: URL(fileURLWithPath: out)) }; return }
        guard let steps = plan["steps"] as? [[String: Any]] else { return }
        Task { @MainActor in
            let dir = URL(fileURLWithPath: out)
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            try? await Task.sleep(nanoseconds: 700_000_000)
            var report: [[String: Any]] = []
            var comps: [UUID: FrameCompositor] = [:]
            @MainActor func compositors() {
                for s in Store.shared.show.screens where comps[s.id] == nil || comps[s.id]!.width != s.width || comps[s.id]!.height != s.height {
                    comps[s.id]?.stop()
                    let size = CGSize(width: s.width, height: s.height)
                    let c = FrameCompositor(screenID: s.id, width: s.width, height: s.height, frameRate: 25, keying: false,
                                            placement: .init(screen: size, region: CGRect(origin: .zero, size: size)), stage: s.role == .stage)
                    c.start()
                    comps[s.id] = c
                }
            }
            for st in steps {
                var r: [String: Any] = ["name": st["name"] ?? ""]
                var answers: [String] = []
                for call in st["calls"] as? [[Any]] ?? [] {
                    let a = await AssistantTools.run(call[0] as? String ?? "", call.count > 1 ? call[1] as? [String: Any] ?? [:] : [:]) { _ in true }
                    answers.append((a.isError ? "ERROR " : "") + String(a.text.prefix(600)))
                }
                r["answers"] = answers
                compositors()
                try? await Task.sleep(nanoseconds: UInt64((st["wait"] as? Double ?? 1.2) * 1e9))
                if st["shot"] as? Bool ?? true {
                    var ms: [String: Double] = [:]
                    for s in Store.shared.show.screens {
                        guard let c = comps[s.id] else { continue }
                        let t = CFAbsoluteTimeGetCurrent()
                        var buf: CVPixelBuffer?
                        for _ in 0..<5 { buf = c.renderFrame() }
                        ms[s.name] = ((CFAbsoluteTimeGetCurrent() - t) * 200 * 10).rounded() / 10
                        guard let buf else { continue }
                        let k = min(1, CGFloat(plan["width"] as? Double ?? 1600) / CGFloat(s.width))
                        let img = CIImage(cvPixelBuffer: buf).transformed(by: CGAffineTransform(scaleX: k, y: k))
                        let name = "\(st["name"] ?? "step")-\(s.name)".replacingOccurrences(of: "/", with: "_")
                        try? NSBitmapImageRep(ciImage: img).representation(using: .png, properties: [:])?.write(to: dir.appendingPathComponent(name + ".png"))
                    }
                    r["ms_per_frame"] = ms
                }
                report.append(r)
            }
            for c in comps.values { c.stop() }
            Store.shared.saveNow()
            if let j = try? JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]) {
                try? j.write(to: dir.appendingPathComponent("report.json"))
            }
            NSApp.terminate(nil)
        }
    }

    /// {"out": folder, "width": 800, "looks": [{"name": "song-3", "file": "….pro", "index": 3}]}: slides straight from ProPresenter files, drawn
    /// over black (a picture each) to lay beside ProPresenter's own; report.json has what each became. Nothing is saved to the library.
    static func shoot(_ looks: [[String: Any]], plan: [String: Any], out: URL) async {
        try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        try? await Task.sleep(nanoseconds: 300_000_000)
        ProPresenterImport.keepsLook = true
        defer { ProPresenterImport.keepsLook = false }
        var files: [String: Presentation] = [:]
        var report: [String: Any] = [:]
        let enc = JSONEncoder(); enc.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        for l in looks {
            guard let file = l["file"] as? String, let name = l["name"] as? String else { continue }
            if files[file] == nil { files[file] = try? ProPresenterImport.presentation(from: URL(fileURLWithPath: file)) }
            guard var p = files[file] else { report[name] = "unreadable"; continue }
            if l["arranged"] as? Bool != true { p.arrangementID = nil }
            let slides = p.ordered(), i = l["index"] as? Int ?? 0
            guard slides.indices.contains(i) else { report[name] = "no slide \(i) of \(slides.count)"; continue }
            let s = slides[i].slide, d = s.designSize
            let view = SlideCanvas(slide: s, theme: Theme(name: "Празна"), live: false, showsSlideMedia: true).environment(\.wordsCanvas, d)
                .frame(width: d.width, height: d.height).background(Color.black)
            let r = ImageRenderer(content: view); r.scale = CGFloat(plan["width"] as? Double ?? 800) / d.width
            let t = CFAbsoluteTimeGetCurrent()
            guard let cg = r.cgImage else { report[name] = "no picture"; continue }
            let ms = ((CFAbsoluteTimeGetCurrent() - t) * 10_000).rounded() / 10
            try? NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:])?.write(to: out.appendingPathComponent(name.replacingOccurrences(of: "/", with: "_") + ".png"))
            report[name] = ["ms": ms, "slide": (try? enc.encode(s)).map { String(decoding: $0, as: UTF8.self) } ?? ""]
        }
        if let j = try? JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]) { try? j.write(to: out.appendingPathComponent("report.json")) }
        NSApp.terminate(nil)
    }
}
#endif
