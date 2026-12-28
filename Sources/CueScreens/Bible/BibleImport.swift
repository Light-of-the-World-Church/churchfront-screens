// Our addition (not in Churchfront Screens): reads a whole Bible from the files Bibles come in: OSIS, USFX, Zefania and OpenSong XML,
// USFM (one file, a folder or a zip), this app's own JSON, and plain text or tables with a reference on every line.
import Foundation

enum BibleImport {
    struct Problem: LocalizedError { var message: String; var errorDescription: String? { message } }

    /// Book code → chapter → verse → words, in the order the books came.
    struct Collected {
        var order: [String] = [], names: [String: String] = [:], text: [String: [Int: [Int: String]]] = [:]
        var title: String?, short: String?, language: String?, rights: String?

        mutating func put(_ book: String, _ c: Int, _ v: Int, _ s: String) {
            guard c > 0, c < 200, v > 0, v < 200 else { return }
            let t = BibleImport.clean(s)
            guard !t.isEmpty else { return }
            if text[book] == nil { order.append(book); text[book] = [:] }
            if let old = text[book]![c]?[v] { text[book]![c]![v] = old + " " + t } else { text[book]![c, default: [:]][v] = t }
        }
    }

    /// Reads the Bible in a file, a zip or a folder. `name` and `short` stand in when the file doesn't say.
    static func read(_ url: URL, name: String? = nil, short: String? = nil) throws -> Bible.File {
        var isDir: ObjCBool = false
        FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir)
        if url.pathExtension.lowercased() == "zip" {
            let dir = try ImageImport.unzip(url); defer { try? FileManager.default.removeItem(at: dir) }
            return try read(dir, name: name ?? url.deletingPathExtension().lastPathComponent, short: short)
        }
        var got = Collected()
        if isDir.boolValue {
            let files = (FileManager.default.enumerator(at: url, includingPropertiesForKeys: nil)?.allObjects as? [URL] ?? [])
                .filter { ["usfm", "sfm", "txt", "xml", "osis", "json", "csv", "tsv", "ptx"].contains($0.pathExtension.lowercased()) && !$0.path.contains("__MACOSX") }
                .sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
            let usfm = files.filter { ["usfm", "sfm", "ptx", "txt"].contains($0.pathExtension.lowercased()) }.compactMap { f in decode(f).flatMap { $0.contains("\\id ") ? $0 : nil } }
            if !usfm.isEmpty { usfm.forEach { readUSFM($0, into: &got) } }
            else if let best = files.max(by: { size($0) < size($1) }) { return try read(best, name: name, short: short) }
        } else {
            guard let s = decode(url) else { throw Problem(message: L10n.t("I couldn't read \(url.lastPathComponent).")) }
            let head = s.prefix(4000).lowercased()
            if let own = try? JSONDecoder().decode(Bible.File.self, from: Data(s.utf8)), !own.books.isEmpty { return try checked(own) }
            if head.contains("<") && head.contains("<?xml") || head.trimmingCharacters(in: .whitespacesAndNewlines).hasPrefix("<") { readXML(Data(s.utf8), into: &got) }
            else if s.contains("\\id ") && s.contains("\\v ") { readUSFM(s, into: &got) }
            else { readLines(s, into: &got) }
        }
        guard !got.order.isEmpty else {
            throw Problem(message: L10n.t("\(url.lastPathComponent) has no Bible text I can read. OSIS, USFX, Zefania, OpenSong, USFM and text with a reference on every line work."))
        }
        return try checked(file(got, name: name ?? got.title ?? url.deletingPathExtension().lastPathComponent, short: short ?? got.short))
    }

    private static func size(_ u: URL) -> Int { (try? u.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0 }
    /// UTF-8 or UTF-16, else the old Windows letters Bulgarian texts were typed in.
    private static func decode(_ u: URL) -> String? {
        guard let d = try? Data(contentsOf: u) else { return nil }
        if d.starts(with: [0xFF, 0xFE]) || d.starts(with: [0xFE, 0xFF]) { return String(data: d, encoding: .utf16) }
        return String(data: d, encoding: .utf8).map { $0.hasPrefix("\u{FEFF}") ? String($0.dropFirst()) : $0 } ?? String(data: d, encoding: .windowsCP1251)
    }

    static func clean(_ s: String) -> String {
        var t = s.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
        t = t.replacingOccurrences(of: #"\s+([,;:.?!…»”])"#, with: "$1", options: .regularExpression)
        return t.trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: "¶")))
    }

    private static func file(_ g: Collected, name: String, short: String?) -> Bible.File {
        let usual = Dictionary(BibleBooks.all.enumerated().map { ($1.code, $0) }, uniquingKeysWith: { a, _ in a })
        // The usual order, so a file with its books by letter still opens at Genesis.
        let order = g.order.enumerated().sorted { (usual[$0.element] ?? 500 + $0.offset) < (usual[$1.element] ?? 500 + $1.offset) }.map(\.element)
        var letters = (cyrillic: 0, latin: 0)
        for c in (g.text[order[0]]?[1] ?? [:]).values.joined().prefix(4000) { if ("а"..."я").contains(c.lowercased()) { letters.cyrillic += 1 } else if c.isASCII, c.isLetter { letters.latin += 1 } }
        // Bulgarian has no ы, э or ё; a Cyrillic text with them is another language.
        let sample = (g.text[order[0]]?[1] ?? [:]).values.joined()
        let guess = letters.cyrillic > letters.latin ? (sample.contains { "ыэё".contains($0) } ? "ru" : "bg") : "en"
        let lang = ["bul": "bg", "eng": "en", "rus": "ru"][g.language?.lowercased() ?? ""] ?? g.language.map { String($0.prefix(2)).lowercased() } ?? guess
        let books = order.map { code -> Bible.Book in
            let ch = g.text[code]!, last = ch.keys.max() ?? 0
            let e = BibleBooks.entry(code)
            return Bible.Book(name: g.names[code] ?? (lang == "bg" ? e?.bulgarian : e?.english) ?? code, code: e == nil ? nil : code, chapters: (1...max(1, last)).map { c in
                let vs = ch[c] ?? [:]
                return vs.isEmpty ? [] : (1...vs.keys.max()!).map { vs[$0] ?? "" }
            })
        }
        let abbr = short ?? initials(name)
        return Bible.File(translation: name, abbreviation: abbr, language: lang, rights: g.rights, books: books)
    }

    /// "Ревизирано издание" → "РИ".
    static func initials(_ name: String) -> String {
        let words = name.split { !$0.isLetter && !$0.isNumber }
        if words.count == 1 { return String(words[0].prefix(8)) }
        return words.map { $0.allSatisfy(\.isNumber) ? " " + $0 : String($0.prefix(1)).uppercased() }.joined().trimmingCharacters(in: .whitespaces)
    }

    private static func checked(_ f: Bible.File) throws -> Bible.File {
        let verses = f.books.reduce(0) { $0 + $1.chapters.reduce(0) { $0 + $1.filter { !$0.isEmpty }.count } }
        guard verses >= 20 else { throw Problem(message: L10n.t("There are only \(verses) verses in that file.")) }
        return f
    }

    // MARK: XML

    private static func readXML(_ d: Data, into g: inout Collected) {
        let r = XMLReader(); r.got = g
        let p = XMLParser(data: d); p.shouldResolveExternalEntities = false; p.delegate = r; p.parse()
        r.close(); g = r.got
    }

    private final class XMLReader: NSObject, XMLParserDelegate {
        var got = Collected()
        private var book: String?, chapter = 0, verse = 0, words = "", skipping = 0, meta: String?, metaText = "", inWork = false
        private static let skipped: Set<String> = ["note", "f", "x", "title", "head", "s", "h", "toc", "id", "d", "caption", "remark", "rem", "fig", "rdg", "prolog", "ref_tag", "r", "sr", "mt", "ms"]

        func close() { if let b = book, verse > 0 { got.put(b, chapter, verse, words) }; words = ""; verse = 0 }
        private func open(_ b: String?, _ c: Int?, _ v: Int?) {
            close()
            if let b { book = b }; if let c { chapter = c }; verse = v ?? 0
        }
        private func number(_ s: String?) -> Int? { s.flatMap { Int($0.prefix { $0.isNumber }) } }

        func parser(_ p: XMLParser, didStartElement name: String, namespaceURI: String?, qualifiedName: String?, attributes a: [String: String]) {
            let n = (name.split(separator: ":").last.map(String.init) ?? name).lowercased()
            let at = Dictionary(a.map { ($0.key.lowercased(), $0.value) }, uniquingKeysWith: { x, _ in x })
            if skipping > 0 { skipping += 1; return }
            if book == nil || inWork {   // what the file says about itself
                if n == "work" { inWork = true }
                if n == "osistext" { got.language = at["xml:lang"] ?? at["lang"]; got.short = at["osisidwork"] }
                if n == "xmlbible" || n == "bible" { got.title = at["biblename"] ?? at["name"] ?? at["title"] ?? got.title; got.short = at["abbreviation"] ?? at["abbrev"] ?? got.short; got.language = at["language"] ?? at["lang"] ?? got.language }
                if ["title", "language", "rights", "identifier", "languagecode"].contains(n) { meta = n; metaText = ""; return }
            }
            switch n {
            case "div" where at["type"] == "book": open(BibleBooks.code(at["osisid"] ?? ""), 0, nil)
            case "biblebook":
                let b = number(at["bnumber"]).flatMap { BibleBooks.all.indices.contains($0 - 1) && $0 <= 66 ? BibleBooks.all[$0 - 1].code : nil }
                let code = at["bname"].flatMap { BibleBooks.code($0) } ?? b ?? at["bsname"].flatMap { BibleBooks.code($0) }
                open(code, 0, nil); if let code, let nm = at["bname"] { got.names[code] = nm }
            case "book", "b":
                let nm = at["id"] ?? at["n"] ?? at["name"] ?? at["code"] ?? ""
                if let c = BibleBooks.code(nm) ?? number(at["number"]).flatMap({ BibleBooks.all.indices.contains($0 - 1) && $0 <= 66 ? BibleBooks.all[$0 - 1].code : nil }) {
                    open(c, 0, nil); if let nm = at["n"] ?? at["name"] { got.names[c] = nm }
                }
            case "chapter", "c":
                if at["eid"] != nil { close(); return }
                if let o = at["osisid"] ?? at["sid"], o.contains(".") { let q = o.split(separator: "."); open(BibleBooks.code(String(q[0])), number(String(q[1])), nil) }
                else { open(nil, number(at["cnumber"] ?? at["id"] ?? at["n"] ?? at["number"]), nil) }
            case "verse", "vers", "v":
                if at["eid"] != nil { close(); return }
                if let o = at["osisid"] ?? at["sid"], o.contains(".") {   // "John.3.16 John.3.17" is one text for two verses
                    let q = o.split(separator: " ")[0].split(separator: "."); if q.count > 2 { open(BibleBooks.code(String(q[0])), number(String(q[1])), number(String(q[2]))) }
                } else { open(nil, nil, number(at["vnumber"] ?? at["id"] ?? at["n"] ?? at["number"])) }
            case "ve": close()
            case "lb", "br", "l", "p", "q": words += " "
            default: if XMLReader.skipped.contains(n) { skipping = 1 }
            }
        }
        func parser(_ p: XMLParser, foundCharacters s: String) {
            if meta != nil { metaText += s } else if skipping == 0, verse > 0 { words += s }
        }
        func parser(_ p: XMLParser, didEndElement name: String, namespaceURI: String?, qualifiedName: String?) {
            let n = (name.split(separator: ":").last.map(String.init) ?? name).lowercased()
            if skipping > 0 { skipping -= 1; return }
            if let m = meta, m == n {
                let t = BibleImport.clean(metaText); meta = nil
                guard !t.isEmpty else { return }
                switch m {
                case "title": got.title = got.title ?? t
                case "language", "languagecode": got.language = got.language ?? t
                case "rights": got.rights = got.rights ?? t
                default: if t.count <= 12 { got.short = got.short ?? t }
                }
                return
            }
            if n == "work" { inWork = false }
            // A verse that holds its text ends here; a milestone (no text yet) goes on to the next one.
            if ["verse", "vers", "v"].contains(n), !words.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { close() }
            if ["chapter", "c", "biblebook", "book", "b"].contains(n), !words.isEmpty { close() }
        }
    }

    // MARK: USFM

    private static func readUSFM(_ s: String, into g: inout Collected) {
        guard let r = s.range(of: #"\\id\s+(\w{3})"#, options: .regularExpression), let code = BibleBooks.code(String(s[r].suffix(3))) ?? (s[r].suffix(3).count == 3 ? String(s[r].suffix(3)).uppercased() : nil), BibleBooks.entry(code) != nil else { return }
        if let h = s.range(of: #"\\h1?\s+[^\\\r\n]+"#, options: .regularExpression) { g.names[code] = clean(String(s[h].drop { !$0.isWhitespace })) }
        // Notes and cross references go with their text; headings go to the end of their line; the other marks go and their words stay.
        var t = s.replacingOccurrences(of: #"\\(f|fe|x|fig)\s.*?\\\1\*"#, with: "", options: [.regularExpression])
        t = t.replacingOccurrences(of: #"\\(id|ide|h\d?|toc\d?|toca\d?|mt\d?|mte\d?|ms\d?|mr|s\d?|sr|r|d|sp|rem|sts|cl|cp|cd|is\d?|ip|iot|io\d?|usfm)(\s[^\r\n]*|(?=[\r\n]))"#, with: "", options: .regularExpression)
        t = t.replacingOccurrences(of: #"\\\+?w\s+([^|\\]*)(\|[^\\]*)?\\\+?w\*"#, with: "$1", options: .regularExpression)
        var c = 0
        for part in t.components(separatedBy: "\\c ").dropFirst() {
            c = Int(part.prefix { $0.isNumber }) ?? c + 1
            for v in part.components(separatedBy: "\\v ").dropFirst() {
                guard let n = Int(v.prefix { $0.isNumber }) else { continue }
                let rest = v.drop { !$0.isWhitespace }
                g.put(code, c, n, String(rest).replacingOccurrences(of: #"\\\+?[a-z]+\d*\*?"#, with: " ", options: .regularExpression))
            }
        }
    }

    // MARK: Text

    /// "Йоан 3:16 Защото Бог…", "Битие|1|1|В начало…", "43,3,16,…" or tabs between them; a line that has only a book or a chapter names it for the next ones.
    private static func readLines(_ s: String, into g: inout Collected) {
        let full = try! NSRegularExpression(pattern: #"^\s*((?:[1-4]\s*)?\p{L}[\p{L} .]*?)\s*(\d+)\s*[:.]\s*(\d+)\s*[.:)\-–]?\s+(.+)$"#)
        let table = try! NSRegularExpression(pattern: #"^\s*"?((?:[1-4]\s*)?[^|\t;,"]+?)"?\s*[|\t;,]\s*"?(\d+)"?\s*[|\t;,]\s*"?(\d+)"?\s*[|\t;,]\s*"?(.+?)"?\s*$"#)
        for raw in s.split(whereSeparator: \.isNewline) {
            let l = String(raw), all = NSRange(l.startIndex..., in: l)
            guard let m = table.firstMatch(in: l, range: all) ?? full.firstMatch(in: l, range: all) else { continue }
            func p(_ i: Int) -> String { Range(m.range(at: i), in: l).map { String(l[$0]) } ?? "" }
            let b = p(1).trimmingCharacters(in: .whitespaces)
            let code = Int(b).flatMap { (1...66).contains($0) ? BibleBooks.all[$0 - 1].code : nil } ?? BibleBooks.code(b)
            if let code, let c = Int(p(2)), let v = Int(p(3)) {
                if g.names[code] == nil, Int(b) == nil, b.count > 3 { g.names[code] = b }
                g.put(code, c, v, p(4).replacingOccurrences(of: "\"\"", with: "\""))
            }
        }
    }
}
