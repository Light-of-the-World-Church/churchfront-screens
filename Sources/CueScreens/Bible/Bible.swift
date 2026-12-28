import Foundation

/// Scripture: any translation the church added (BibleShelf), and built in the King James Version, public
/// domain, bundled with the app. Look up any reference people actually type
/// ("John 3:16", "jn 3:16-18", "1 Cor 13:4–7", "Psalm 23", "Luke 10:38-42;
/// Matthew 11:28-30") and turn it into slides.
final class Bible: @unchecked Sendable {
    static let kjv = Bible(resource: "KJV")

    struct Book: Codable { var name: String; var code: String?; var chapters: [[String]] }
    /// Ours: the file also says its language and whose the text is, and a book may carry its code (BibleBooks).
    struct File: Codable { var translation: String; var abbreviation: String; var language: String?; var rights: String?; var books: [Book] }

    let translation: String
    let abbreviation: String
    let language: String
    let rights: String?
    let books: [Book]
    /// Where an added Bible is kept; nil for the one built in.
    var file: URL?
    /// Ours: each book's code, in the order of `books`.
    private let codes: [String?]

    /// Ours: a Bible the church added (BibleShelf, BibleImport).
    init(_ f: File, at url: URL? = nil) {
        translation = f.translation; abbreviation = f.abbreviation; language = f.language ?? "en"; rights = f.rights; books = f.books; file = url
        codes = f.books.map { $0.code ?? BibleBooks.code($0.name) }
    }

    init(resource: String) {
        var url = Bundle.main.url(forResource: resource, withExtension: "json", subdirectory: "Bibles")
        #if DEBUG
        if url == nil {
            // A development build runs from .build, next to the project's Resources. Debug only, so a release
            // binary doesn't carry the path of the folder it was built in.
            let here = URL(fileURLWithPath: #filePath)
            url = here.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
                .deletingLastPathComponent().appendingPathComponent("Resources/Bibles/\(resource).json")
        }
        #endif
        if let url, let data = try? Data(contentsOf: url), let f = try? JSONDecoder().decode(File.self, from: data) {
            translation = f.translation; abbreviation = f.abbreviation; language = f.language ?? "en"; rights = f.rights
            // The source sets a space before some punctuation ("the LORD , all").
            let rx = try? NSRegularExpression(pattern: #"\s+([,;:.?!])"#)
            let clean = f.books.map { b in
                Book(name: b.name, code: b.code, chapters: b.chapters.map { ch in ch.map { v in
                    rx.map { $0.stringByReplacingMatches(in: v, range: NSRange(v.startIndex..., in: v), withTemplate: "$1") } ?? v
                } })
            }
            books = clean; codes = clean.map { $0.code ?? BibleBooks.code($0.name) }
        } else {
            translation = "King James Version"; abbreviation = "KJV"; language = "en"; rights = nil; books = []; codes = []
        }
    }

    // MARK: References

    struct Verse: Hashable { var book: Int; var chapter: Int; var verse: Int; var text: String }

    struct Passage {
        var reference: String           // as it should print: "1 Corinthians 13:4–7"
        var verses: [Verse]
    }

    struct Problem: LocalizedError { var message: String; var errorDescription: String? { message } }

    /// A book by its name in this Bible, in English or in Bulgarian, written out or short.
    func bookIndex(_ name: String) -> Int? {
        let k = BibleBooks.fold(name)
        guard !k.isEmpty else { return nil }
        if let c = BibleBooks.code(name, among: Set(codes.compactMap { $0 })), let i = codes.firstIndex(of: c) { return i }
        if let i = books.firstIndex(where: { BibleBooks.fold($0.name) == k }) { return i }
        let starts = books.indices.filter { BibleBooks.fold(books[$0].name).hasPrefix(k) }
        return starts.count == 1 ? starts[0] : nil
    }

    /// The book's everyday name in the Bible's own language: "Йоан", not "Евангелие от Йоан".
    func bookName(_ i: Int) -> String {
        guard let e = codes[i].flatMap(BibleBooks.entry) else { return books[i].name }
        return language.hasPrefix("bg") ? e.bulgarian : language.hasPrefix("en") ? e.english : books[i].name
    }

    /// One or more passages, separated by semicolons. "11:28-30" after a
    /// passage keeps its book; "28-30" keeps its book and chapter.
    func passages(_ text: String) throws -> [Passage] {
        guard !books.isEmpty else { throw Problem(message: L10n.t("The \(abbreviation) text isn't in this build of the app.")) }
        let cleaned = text.replacingOccurrences(of: "–", with: "-").replacingOccurrences(of: "—", with: "-")
        var out: [Passage] = []
        var lastBook: Int?
        var lastChapter: Int?
        for part in cleaned.split(separator: ";").map({ $0.trimmingCharacters(in: .whitespaces) }) where !part.isEmpty {
            // Split "1 Corinthians 13:4-7" into the book words and the numbers.
            let pattern = #"^\s*((?:[1-4](?:-[\p{L}]{2})?\s*)?\p{L}[\p{L} .,]*?)?\s*(\d+)(?::(\d+))?(?:\s*-\s*(\d+)(?::(\d+))?)?\s*(?:[,]\s*(.*))?$"#
            guard let rx = try? NSRegularExpression(pattern: pattern),
                  let m = rx.firstMatch(in: part, range: NSRange(part.startIndex..., in: part)) else {
                throw Problem(message: L10n.t("I couldn't read \"\(part)\" as a reference. Try \"John 3:16\" or \"Psalm 23\"."))
            }
            func g(_ i: Int) -> String? {
                guard let r = Range(m.range(at: i), in: part) else { return nil }
                let s = part[r].trimmingCharacters(in: .whitespaces)
                return s.isEmpty ? nil : s
            }
            var book = lastBook
            if let name = g(1) {
                guard let b = bookIndex(name) else { throw Problem(message: L10n.t("There's no book called \(name).")) }
                book = b
            }
            guard let b = book else { throw Problem(message: L10n.t("\"\(part)\" needs a book name.")) }
            let n1 = Int(g(2) ?? "") ?? 1
            var chapter: Int, from: Int?, toChapter: Int?, to: Int?
            if let v = g(3).flatMap(Int.init) {
                chapter = n1; from = v
                if let a = g(4).flatMap(Int.init) {
                    if let b2 = g(5).flatMap(Int.init) { toChapter = a; to = b2 } else { to = a }
                }
            } else if g(1) == nil, let c = lastChapter {
                // "28-30" after "Matthew 11:25": verses in the same chapter.
                chapter = c; from = n1; to = g(4).flatMap(Int.init)
            } else if books[b].chapters.count == 1 {
                // A one-chapter book (Jude, Obadiah, Philemon): "Jude 3" is verse 3.
                chapter = 1; from = n1; to = g(4).flatMap(Int.init)
            } else {
                chapter = n1; from = nil
                if let a = g(4).flatMap(Int.init) { toChapter = a }
            }
            let bk = books[b], called = bookName(b)
            guard bk.chapters.indices.contains(chapter - 1) else {
                throw Problem(message: L10n.t("\(called) has \(bk.chapters.count) chapter\(bk.chapters.count == 1 ? "" : "s")."))
            }
            var verses: [Verse] = []
            let lastCh = min(toChapter ?? chapter, bk.chapters.count)
            for c in chapter...max(chapter, lastCh) {
                let ch = bk.chapters[c - 1]
                let start = c == chapter ? (from ?? 1) : 1
                // "John 3:16" is one verse; "John 3" (or 3-4) is whole chapters.
                let end = c == lastCh ? min(to ?? (from != nil && toChapter == nil ? start : ch.count), ch.count) : ch.count
                guard start >= 1, start <= ch.count else {
                    throw Problem(message: L10n.t("\(called) \(c) has \(ch.count) verses."))
                }
                for v in start...max(start, end) { if !ch[v - 1].isEmpty { verses.append(Verse(book: b, chapter: c, verse: v, text: ch[v - 1])) } }
            }
            guard !verses.isEmpty else { throw Problem(message: L10n.t("This translation has no such verse.")) }
            out.append(Passage(reference: reference(verses), verses: verses))
            lastBook = b
            lastChapter = verses.last?.chapter
        }
        guard !out.isEmpty else { throw Problem(message: L10n.t("Give a reference, like John 3:16.")) }
        return out
    }

    /// "John 3:16", "John 3:16–18", "Psalm 23", "Psalm 23:1–24:2".
    func reference(_ verses: [Verse]) -> String {
        guard let a = verses.first, let z = verses.last else { return "" }
        let book = bookName(a.book)
        let name = codes[a.book] == "PSA" && a.chapter == z.chapter ? (["Psalms": "Psalm", "Псалми": "Псалм"][book] ?? book) : book
        if a.chapter == z.chapter {
            let whole = a.verse == 1 && z.verse == books[a.book].chapters[a.chapter - 1].count
            if whole { return "\(name) \(a.chapter)" }
            return a.verse == z.verse ? "\(name) \(a.chapter):\(a.verse)" : "\(name) \(a.chapter):\(a.verse)–\(z.verse)"
        }
        return "\(name) \(a.chapter):\(a.verse)–\(z.chapter):\(z.verse)"
    }

    // MARK: Slides

    /// Verses gathered onto slides: whole verses, a slide filling to about
    /// `maxChars`; a verse too long for one slide is split at a sentence or
    /// clause. Each slide's label is the reference it covers.
    func slides(for p: Passage, maxChars: Int = 220, verseNumbers: Bool = false) -> [(text: String, label: String)] {
        var out: [(String, String)] = []
        var cur: [String] = [], curVerses: [Verse] = []
        func flush() {
            guard !cur.isEmpty else { return }
            out.append((cur.joined(separator: " "), reference(curVerses)))
            cur = []; curVerses = []
        }
        for v in p.verses {
            let shown = verseNumbers ? "\(v.verse) \(v.text)" : v.text
            if shown.count > maxChars {
                flush()
                for piece in Self.split(shown, maxChars) { out.append((piece, reference([v]))) }
                continue
            }
            if cur.joined(separator: " ").count + shown.count + 1 > maxChars { flush() }
            cur.append(shown); curVerses.append(v)
        }
        flush()
        return out
    }

    private static func split(_ s: String, _ max: Int) -> [String] {
        var parts: [String] = []
        var rest = Substring(s)
        while rest.count > max {
            let window = rest.prefix(max)
            let cut = window.lastIndex(where: { ".;:?!".contains($0) }) ?? window.lastIndex(of: ",") ?? window.lastIndex(of: " ") ?? window.endIndex
            let end = cut == window.endIndex ? cut : rest.index(after: cut)
            parts.append(rest[..<end].trimmingCharacters(in: .whitespaces))
            rest = rest[end...]
        }
        let tail = rest.trimmingCharacters(in: .whitespaces)
        if !tail.isEmpty { parts.append(tail) }
        return parts
    }

    /// A scripture presentation: a group per passage, a slide per screenful,
    /// the reference on each slide's label and, for the stage, the whole
    /// passage in the first slide's notes.
    @MainActor
    func presentation(_ passages: [Passage], name: String? = nil, maxChars: Int = 220, verseNumbers: Bool = false) -> Presentation {
        var p = Presentation(name: name ?? passages.map(\.reference).joined(separator: "; ") + " (\(abbreviation))", kind: .scripture)
        for passage in passages {
            var g = SlideGroup(name: passage.reference, color: SlideGroup.defaultColor(for: "Scripture"))
            for (i, s) in slides(for: passage, maxChars: maxChars, verseNumbers: verseNumbers).enumerated() {
                var slide = Slide.text(s.text + "\n" + s.label + " " + abbreviation, label: s.label)
                if i == 0 { slide.notes = passage.verses.map { "\($0.verse) \($0.text)" }.joined(separator: " ") }
                g.slides.append(slide)
            }
            p.groups.append(g)
        }
        p.themeID = nil   // follows the Scripture theme
        return p
    }
}
