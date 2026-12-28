// Our addition (not in Churchfront Screens): the Bibles the church has. King James is built in; any other is added from a file the
// church may use, and kept in the library's Bibles folder.
import Foundation
import Observation

@MainActor @Observable
final class BibleShelf {
    static let shared = BibleShelf()
    private(set) var added: [Bible] = []
    @ObservationIgnored private var loaded: String?
    private static let key = "bible"

    private var folder: URL { Store.shared.root.appendingPathComponent("Bibles") }
    var all: [Bible] { load(); return added + (Bible.kjv.books.isEmpty ? [] : [.kjv]) }

    /// The translation in use: the one picked last, else the first added, else King James.
    var current: Bible {
        get {
            let picked = UserDefaults.standard.string(forKey: Self.key)
            return all.first { $0.abbreviation == (chosen ?? picked) } ?? all.first ?? .kjv
        }
        set { chosen = newValue.abbreviation; if !Self.testing { UserDefaults.standard.set(newValue.abbreviation, forKey: Self.key) } }
    }
    private var chosen: String?
    private static let testing = ProcessInfo.processInfo.environment.keys.contains { $0.hasPrefix("CUESCREENS_") && $0.hasSuffix("TEST") }

    /// "РИ", "kjv" or the full name; nil when there is none like it.
    func named(_ s: String) -> Bible? {
        let k = s.lowercased().trimmingCharacters(in: .whitespaces)
        return all.first { $0.abbreviation.lowercased() == k || $0.translation.lowercased() == k }
    }

    private func load() {
        // By path: a folder URL made before the folder exists isn't equal to one made after.
        guard loaded != folder.path else { return }
        loaded = folder.path
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        added = files.filter { $0.pathExtension == "json" }.compactMap { u in
            (try? Data(contentsOf: u)).flatMap { try? JSONDecoder().decode(Bible.File.self, from: $0) }.map { Bible($0, at: u) }
        }.sorted { $0.translation.localizedStandardCompare($1.translation) == .orderedAscending }
    }

    /// Keeps a Bible read from a file. One with the same short name is replaced.
    @discardableResult
    func add(_ f: Bible.File) throws -> Bible {
        load()
        var f = f
        if f.abbreviation.lowercased() == Bible.kjv.abbreviation.lowercased() { f.abbreviation += " 2" }
        let name = f.abbreviation.map { $0.isLetter || $0.isNumber || " -".contains($0) ? String($0) : "" }.joined().ifEmpty("Bible")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = added.first { $0.abbreviation == f.abbreviation }?.file ?? folder.appendingPathComponent(name + ".json")
        try JSONEncoder().encode(f).write(to: url, options: .atomic)
        let b = Bible(f, at: url)
        added.removeAll { $0.file == url }; added.append(b)
        added.sort { $0.translation.localizedStandardCompare($1.translation) == .orderedAscending }
        current = b
        return b
    }

    /// Takes an added Bible off the shelf; its file goes to the Trash.
    func remove(_ b: Bible) {
        guard let u = b.file else { return }
        try? FileManager.default.trashItem(at: u, resultingItemURL: nil)
        added.removeAll { $0.file == u }
        if chosen == b.abbreviation { chosen = nil }
    }
}
