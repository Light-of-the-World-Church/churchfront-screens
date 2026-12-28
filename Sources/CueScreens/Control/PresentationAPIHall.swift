import AppKit
import AVFoundation

// Ours (not in Churchfront Screens): the rest of ProPresenter's published network API (openapi.propresenter.com) that this church's
// scene controller uses, on the same port and behind the same checks as PresentationAPI. Shapes come from the public document.
extension PresentationAPI {
    /// nil: not one of ours, PresentationAPI answers it.
    static func hall(_ req: HTTPRequest, _ rest: [String]) -> HTTPResponse? {
        let store = Store.shared, live = Live.shared, get = req.method == "GET"
        func run(_ a: Action) -> HTTPResponse { live.perform(a, source: "Presentation API"); return done }
        var done: HTTPResponse { HTTPResponse(status: 204, contentType: "text/plain", body: Data()) }
        func ident(_ id: UUID, _ name: String, _ i: Int) -> [String: Any] { ["uuid": id.uuidString, "name": name, "index": i] }
        func at<T>(_ list: [T], _ s: String, id: (T) -> UUID, name: (T) -> String) -> Int? {
            if let u = UUID(uuidString: s) { return list.firstIndex { id($0) == u } }
            if let i = Int(s) { return list.indices.contains(i) ? i : nil }
            return list.firstIndex { name($0).caseInsensitiveCompare(s) == .orderedSame }
        }
        var body: Any? { try? JSONSerialization.jsonObject(with: req.body, options: .fragmentsAllowed) }
        /// The published API answers some requests with a bare value.
        func bare(_ v: Any) -> HTTPResponse {
            HTTPResponse(status: 200, contentType: "application/json; charset=utf-8", body: (try? JSONSerialization.data(withJSONObject: v, options: .fragmentsAllowed)) ?? Data())
        }
        let stages = store.show.screens.filter { $0.role == .stage }, audience = store.show.screens.filter { $0.role != .stage }

        switch rest[0] {
        case "media":
            let lists = store.show.mediaCollections
            func title(_ c: ItemCollection, _ i: Int) -> [String: Any] { ident(c.id, c.name, i) }
            if rest.count == 2, rest[1] == "playlists" {
                return .json(lists.enumerated().map { ["id": title($1, $0), "type": "playlist", "children": [Any]()] as [String: Any] })
            }
            if rest.count == 3, rest[2].hasPrefix("thumbnail") {
                guard let u = UUID(uuidString: rest[1]), let m = store.show.media.first(where: { $0.id == u }), let jpg = thumbnail(m) else { return .error(404, "no such media") }
                return HTTPResponse(status: 200, contentType: "image/jpeg", body: jpg)
            }
            guard rest.count >= 3, rest[1] == "playlist" else { return .error(404, "not found") }
            if rest[2] == "active" {
                let li = live.media.flatMap { m in lists.firstIndex { $0.items.contains(m.id) } }
                guard let li, let m = live.media else { return .json(["playlist": NSNull(), "item": NSNull()]) }
                return .json(["playlist": title(lists[li], li), "item": ident(m.id, stem(m), lists[li].items.firstIndex(of: m.id) ?? 0)])
            }
            guard let li = at(lists, rest[2], id: \.id, name: \.name) else { return .error(404, "no such playlist") }
            let items = lists[li].items.compactMap { id in store.show.media.first { $0.id == id } }
            if rest.count == 3 {
                return .json(["id": title(lists[li], li), "items": items.enumerated().map { i, m in
                    ["id": ident(m.id, stem(m), i), "type": m.kind == .audio ? "audio" : m.kind == .video ? "video" : "image", "artist": "", "duration": 0] as [String: Any]
                }])
            }
            guard rest.count == 5, rest[4] == "trigger", let i = at(items, rest[3], id: \.id, name: stem) else { return .error(404, "no such item") }
            return run(.playMedia(items[i]))

        case "transport":
            // Slides and media share one layer here, so any layer's name means it.
            guard rest.count == 3 else { return .error(404, "not found") }
            let slot = MediaDeck.shared.current, m = live.media?.kind == .video && slot.media?.id == live.media?.id ? live.media : nil, p = slot.player
            func seconds(_ t: CMTime) -> Double { t.isNumeric ? (t.seconds * 1000).rounded() / 1000 : 0 }
            switch rest[2] {
            case "current":
                return .json(["is_playing": m != nil && p.rate != 0, "uuid": m?.id.uuidString ?? "", "name": m.map(stem) ?? "", "artist": "", "audio_only": false,
                              "duration": m == nil ? 0 : seconds(p.currentItem?.duration ?? .zero)])
            case "time":
                if get { return bare(m == nil ? 0.0 : seconds(p.currentTime())) }
                guard m != nil, let t = body as? Double, t >= 0 else { return .error(400, "nothing playing, or no time") }
                p.seek(to: CMTime(seconds: t, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero)
                return done
            case "play": return run(.resumeMedia)
            case "pause": return run(.pauseMedia)
            default: return .error(404, "not found")
            }

        case "look":
            if rest.count == 2, rest[1] == "current" {
                let l = store.currentLook
                return .json(["id": ident(l.id, l.name, store.show.looks.firstIndex { $0.id == l.id } ?? 0), "screens": audience.map { s in
                    let on = l.look(for: s.id).layers
                    return ["video_input": on.contains(.media), "media": on.contains(.media), "slide": on.contains(.slide), "announcements": on.contains(.announcements),
                            "props": on.contains(.props), "messages": on.contains(.messages), "presentation": "", "mask": ""] as [String: Any]
                }])
            }
            guard rest.count == 3, rest[2] == "trigger", let i = at(store.show.looks, rest[1], id: \.id, name: \.name) else { return nil }
            return run(.setLook(store.show.looks[i].id))

        case "status":
            guard rest.count == 2 else { return nil }
            switch rest[1] {
            case "layers":
                return .json(["video_input": live.media?.kind == .camera || live.media?.kind == .ndi, "media": live.media != nil, "slide": live.slide != nil,
                              "announcements": live.announcement != nil, "props": !live.props.isEmpty, "messages": live.message != nil, "audio": AudioDeck.shared.playing != nil])
            case "screens":
                return .json((audience + stages).enumerated().map { i, s in
                    ["id": ident(s.id, s.name, i), "size": ["width": s.width, "height": s.height], "screen_type": s.role == .stage ? "stage" : "audience"] as [String: Any]
                })
            case "audience_screens": return get ? bare(live.showScreens) : nil
            default: return nil
            }

        case "stage":
            guard rest.count >= 2 else { return nil }
            let layouts = store.show.stageLayouts
            switch rest[1] {
            case "message":
                if get { return bare(live.stageMessage ?? "") }
                if req.method == "DELETE" { return run(.hideStageMessage) }
                guard let s = body as? String else { return .error(400, "a text in quotes") }
                return run(.stageMessage(s))
            case "screens": return .json(stages.enumerated().map { ident($1.id, $1.name, $0) })
            case "layouts": return .json(layouts.enumerated().map { ["id": ident($1.id, $1.name, $0)] })
            case "layout_map":
                return .json(stages.enumerated().map { i, s in
                    let l = layouts.firstIndex { $0.id == store.stageLayoutID(for: s) } ?? 0
                    return ["screen": ident(s.id, s.name, i), "layout": layouts.indices.contains(l) ? ident(layouts[l].id, layouts[l].name, l) : [:]] as [String: Any]
                })
            case "screen":
                guard rest.count == 5, rest[3] == "layout", let s = at(stages, rest[2], id: \.id, name: \.name),
                      let l = at(layouts, rest[4], id: \.id, name: \.name) else { return .error(404, "no such screen or layout") }
                return run(.setStageLayout(screen: stages[s].id, layout: layouts[l].id))
            default: return nil
            }

        case "presentation":
            guard rest.count == 2, rest[1] == "slide_index" else { return nil }
            guard let c = live.slide, let p = store.presentation(c.presentationID) else { return .json(["presentation_index": NSNull()]) }
            return .json(["presentation_index": ["index": c.index, "presentation_id": ident(p.id, p.name, 0)]])

        default: return nil
        }
    }

    private static func stem(_ m: MediaRef) -> String { m.path.hasPrefix("/") ? (m.path as NSString).lastPathComponent.replacingOccurrences(of: "." + (m.path as NSString).pathExtension, with: "") : m.name }

    private static func thumbnail(_ m: MediaRef) -> Data? {
        guard let img = StagePicture.cgImage(m) else { return nil }
        let k = min(1, 640 / CGFloat(img.width)), w = Int(CGFloat(img.width) * k), h = max(1, Int(CGFloat(img.height) * k))
        guard let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
        c.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))
        return c.makeImage().flatMap { NSBitmapImageRep(cgImage: $0).representation(using: .jpeg, properties: [.compressionFactor: 0.8]) }
    }
}
