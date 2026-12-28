import Foundation

// Ours (not in Churchfront Screens): ProPresenter's media playlists, read from the workspace's own "Playlists/Media" file. Read only.
// Every item and playlist keeps ProPresenter's id, so an app that names them (the scene controller) finds the same ones here.
//
// Read from this church's own file: root 3 {1 id, 2 name, 12 {1 playlist…}, 13 {1 item…}}; item 5 {1 id, 2 name, 10 {20 {5 media}}};
// a video's media 6 {3 {12: 1 loops, missing stops on its last frame}}.
enum ProPresenterMedia {
    struct Entry { var id: UUID; var name: String; var items: [MediaRef]; var missing: Int }

    static func read(workspace: URL) -> [Entry] {
        guard let d = try? Data(contentsOf: workspace.appendingPathComponent("Playlists/Media")), let root = PBMessage(d).message(3) else { return [] }
        let files = MediaResolver(presentationURL: nil)
        var out: [Entry] = []
        func walk(_ p: PBMessage) {
            if let u = p.message(1)?.string(1).flatMap(UUID.init(uuidString:)), let list = p.message(13)?.messages(1), !list.isEmpty {
                var e = Entry(id: u, name: p.string(2) ?? "Playlist", items: [], missing: 0)
                for it in list {
                    guard let cue = it.message(5) else { continue }
                    let action = cue.message(10)?.message(20)
                    guard var m = files.resolve(action) else { e.missing += 1; continue }
                    m.id = cue.message(1)?.string(1).flatMap(UUID.init(uuidString:)) ?? UUID()
                    if m.kind == .video { m.loop = action?.message(5)?.message(6)?.message(3)?.int(12) ?? 0 != 0 }
                    e.items.append(m)
                }
                out.append(e)
            }
            for k in p.messages(12) { for c in k.messages(1) { walk(c) } }
        }
        walk(root)
        return out
    }

    /// Adds the playlists as collections of the media bin. One that is already here (by id) is brought up to date.
    @MainActor static func bring(workspace: URL) -> [String] {
        let entries = read(workspace: workspace)
        Store.shared.editShow { show in
            var at = Dictionary(show.media.enumerated().map { ($1.id, $0) }, uniquingKeysWith: { a, _ in a })
            for e in entries {
                for m in e.items {
                    if let i = at[m.id] { show.media[i].path = m.path } else { at[m.id] = show.media.count; show.media.append(m) }
                }
                let c = ItemCollection(id: e.id, name: e.name, items: e.items.map(\.id))
                if let i = show.mediaCollections.firstIndex(where: { $0.id == e.id }) { show.mediaCollections[i] = c } else { show.mediaCollections.append(c) }
            }
        }
        return entries.map { "\($0.name): \($0.items.count)" + ($0.missing > 0 ? L10n.t(", \($0.missing) missing") : "") }
    }
}

// Ours: ProPresenter's themes, read from the workspace's own "Themes/<name>/Theme" files as templates of this app. Read only.
// Read from this church's own files: 3 {1 {1 objects, 5 color, 6 size, 7 id}, 2 name, 3 {actions}} for each slide of the theme.
enum ProPresenterThemes {
    static func read(workspace: URL) -> [SlideTemplate] {
        let dir = workspace.appendingPathComponent("Themes")
        let names = ((try? FileManager.default.contentsOfDirectory(atPath: dir.path)) ?? []).sorted { $0.localizedStandardCompare($1) == .orderedAscending }
        let was = ProPresenterImport.keepsLook
        ProPresenterImport.keepsLook = true
        ProPresenterLook.keepsEmptyBoxes = true
        defer { ProPresenterImport.keepsLook = was; ProPresenterLook.keepsEmptyBoxes = false }
        var out: [SlideTemplate] = []
        for name in names {
            guard let d = try? Data(contentsOf: dir.appendingPathComponent(name).appendingPathComponent("Theme")) else { continue }
            let files = MediaResolver(presentationURL: nil)
            for (i, s) in PBMessage(d).messages(3).enumerated() {
                guard let base = s.message(1) else { continue }
                var slide = Slide()
                slide.elements = ProPresenterImport.elements(from: base, media: files)
                slide.background = ProPresenterLook.background(of: base)
                slide.design = ProPresenterImport.design(of: base)
                let own = (s.string(2) ?? "").trimmingCharacters(in: .whitespaces)
                let id = base.message(7)?.string(1).flatMap(UUID.init(uuidString:)) ?? UUID()
                out.append(SlideTemplate(id: id, name: own.isEmpty ? (i == 0 ? name : "\(name) \(i + 1)") : own, folder: name, slide: slide))
            }
        }
        // Copies of one theme share their slides' ids; each template here needs its own.
        var seen = Set<UUID>()
        for i in out.indices where !seen.insert(out[i].id).inserted { out[i].id = UUID() }
        return out
    }

    /// Adds them to the show. One already here (same theme and name) is left alone, since it may have been changed here.
    @MainActor static func bring(workspace: URL) -> [String] {
        let all = read(workspace: workspace)
        var added: [String] = []
        Store.shared.editShow { show in
            for t in all where !show.slideTemplates.contains(where: { $0.folder == t.folder && $0.name == t.name }) {
                show.slideTemplates.append(t); added.append("\(t.folder): \(t.name)")
            }
        }
        return added
    }
}
