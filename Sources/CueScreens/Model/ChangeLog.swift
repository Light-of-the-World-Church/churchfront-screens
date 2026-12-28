import Foundation

/// One change to the library, for Edit mode's Changes list: who made it (Claude through the
/// connector, or someone at the Mac), what it was, when, and the library as it was before it.
struct ChangeEntry: Identifiable {
    enum Who: String { case ai = "AI", you = "You" }
    let id = UUID()
    let who: Who
    let name: String
    let at = Date()
    let before: Store.Snapshot
    var undone = false

    init(who: Who, name: String, before: Store.Snapshot) {
        self.who = who; self.name = name; self.before = before
    }

    /// The show's top-level parts as JSON objects, to tell which ones a change touched and put one back alone.
    static func parts(_ s: ShowConfig) -> [String: NSObject] {
        guard let d = try? JSONEncoder().encode(s),
              let o = try? JSONSerialization.jsonObject(with: d) as? [String: Any] else { return [:] }
        return o.compactMapValues { $0 as? NSObject }
    }

    /// Never taken back by one change: what the room sees now and how the screens are plugged in.
    static let untouchable: Set<String> = ["lookID"]

    static func partName(_ key: String) -> String {
        switch key {
        case "macros", "macroCollections": L10n.t("macros")
        case "looks": L10n.t("looks")
        case "themes", "typeThemes": L10n.t("themes")
        case "playlists", "playlistFolders": L10n.t("the service order")
        case "timers": L10n.t("timers")
        case "messages": L10n.t("messages")
        case "props", "propCollections": L10n.t("overlays")
        case "stageLayouts": L10n.t("stage layouts")
        case "screens", "canvases": L10n.t("screens")
        case "audioPlaylists": L10n.t("music playlists")
        case "media", "mediaCollections", "mediaFolders": L10n.t("media")
        case "control", "mappings": L10n.t("automation and control")
        case "serviceTimes": L10n.t("service times")
        case "transition", "slideTransition", "mediaTransition": L10n.t("transitions")
        case "lowerThirds": L10n.t("lower thirds")
        default: L10n.t("settings")
        }
    }

    /// A name for an operator's change to the show: what parts of it changed.
    static func describe(_ old: ShowConfig, _ new: ShowConfig) -> String {
        let a = parts(old), b = parts(new)
        let keys = Set(a.keys).union(b.keys).filter { a[$0] != b[$0] }.subtracting(untouchable)
        let names = Array(Set(keys.map(partName))).sorted()
        if names.isEmpty { return L10n.t("Changed settings") }
        if names.count == 1, names[0] == partName("macros") {
            let was = Dictionary(old.macros.map { ($0.id, $0) }, uniquingKeysWith: { x, _ in x })
            let changed = new.macros.filter { was[$0.id] != $0 }
            if changed.count == 1 { return was[changed[0].id] == nil ? L10n.t("Added the \(changed[0].name) macro") : L10n.t("Changed the \(changed[0].name) macro") }
        }
        return L10n.t("Changed ") + (names.count > 2 ? names.prefix(2).joined(separator: ", ") + L10n.t(" and more") : names.joined(separator: L10n.t(" and ")))
    }
}
