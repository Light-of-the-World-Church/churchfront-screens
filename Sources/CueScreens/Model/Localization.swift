import Foundation

/// The app's text in the language the user picked. The English text is the key: a string with no
/// entry in the language file shows in English, so a partly translated language still works.
///
/// Language files are `Resources/Locales/<code>.json`: a flat object of English text → translation. To add a language, add its
/// file and a line in `languages`. A sentence with a name or a number in it is one key with numbered places:
/// `L10n.t("Used by \(name) and \(n) more")` looks up "Used by {1} and {2} more", so a translation can move them around.
enum L10n {
    /// The UserDefaults key for the picked language: "system" (follow macOS) or a code from `languages`.
    static let preferenceKey = "appLanguage"
    /// The languages there are files for, English first (it is in the code), each under its own name.
    static let languages: [(code: String, name: String)] = [("en", "English"), ("bg", "Български"), ("de", "Deutsch")]
    /// English until another is picked in Settings, General.
    static let standard = "en"
    /// Test copies speak English, as the tests were written, whatever is picked, unless CUESCREENS_LANG says another.
    static let isTest = ProcessInfo.processInfo.environment.keys.contains { $0.hasPrefix("CUESCREENS_") && $0.hasSuffix("TEST") }
    static let fixed: String? = ProcessInfo.processInfo.environment["CUESCREENS_LANG"] ?? (isTest ? standard : nil)

    /// The language in use right now. Kept, since every label on screen asks for it; a change in Settings is noticed at once.
    static var code: String { lock.lock(); defer { lock.unlock() }; return current() }

    /// Words that are never translated, whatever a language file says: the app's name. A translation for it is ignored.
    static let untranslated: Set<String> = [AppIdentity.name]

    /// The text for an English sentence written in the code, with its names and numbers put in.
    static func t(_ s: Phrase) -> String { s.fill(look(s.key)) }
    /// The text for an English word held in a variable (a title, a kind's name).
    @_disfavoredOverload static func t(_ key: String) -> String { look(key) }

    /// "1 playlist", "3 playlists", for a word held in a variable.
    static func count(_ n: Int, _ one: String) -> String {
        var p = Phrase(stringLiteral: n == 1 ? "{1} \(one)" : "{1} \(one)s")
        p.parts = ["\(n)"]
        return t(p)
    }

    /// An English sentence and what goes in its places.
    struct Phrase: ExpressibleByStringInterpolation {
        var key: String, parts: [String]
        init(stringLiteral v: String) { key = v; parts = [] }
        init(stringInterpolation i: StringInterpolation) { key = i.key; parts = i.parts }
        struct StringInterpolation: StringInterpolationProtocol {
            var key = "", parts: [String] = []
            init(literalCapacity: Int, interpolationCount: Int) {}
            mutating func appendLiteral(_ s: String) { key += s }
            mutating func appendInterpolation<T>(_ v: T) { parts.append(String(describing: v)); key += "{\(parts.count)}" }
        }
        /// Every place filled once, left to right, so a name with braces in it stays as it is.
        func fill(_ s: String) -> String {
            guard !parts.isEmpty else { return s }
            var out = "", rest = Substring(s)
            while let open = rest.firstIndex(of: "{") {
                out += rest[..<open]
                let digits = rest[rest.index(after: open)...].prefix { $0.isNumber }
                if let n = Int(digits), digits.endIndex < rest.endIndex, rest[digits.endIndex] == "}", parts.indices.contains(n - 1) {
                    out += parts[n - 1]; rest = rest[rest.index(after: digits.endIndex)...]
                } else if let n = Int(digits), digits.endIndex < rest.endIndex, rest[digits.endIndex] == ":", parts.indices.contains(n - 1),
                          let end = rest.firstIndex(of: "}"), let bar = rest[digits.endIndex..<end].firstIndex(of: "|") {
                    // {1:slide|slides}: the first for one, the second for any other number.
                    out += parts[n - 1] == "1" ? rest[rest.index(after: digits.endIndex)..<bar] : rest[rest.index(after: bar)..<end]
                    rest = rest[rest.index(after: end)...]
                } else { out += "{"; rest = rest[rest.index(after: open)...] }
            }
            return out + rest
        }
    }

    #if DEBUG
    /// CUESCREENS_LANGMISSING=<file>: writes every text asked for that the language has no words for, to finish a translation by.
    private static let missingFile = ProcessInfo.processInfo.environment["CUESCREENS_LANGMISSING"]
    nonisolated(unsafe) private static var missed: Set<String> = []
    #endif

    #if DEBUG
    /// Runs `body` with the app speaking another language, for the self-tests.
    static func testing(_ code: String, _ body: () -> Void) {
        lock.lock(); _ = current(); let was = picked; picked = code; lock.unlock()
        body()
        lock.lock(); picked = was; lock.unlock()
    }
    #endif

    private static func look(_ key: String) -> String {
        if untranslated.contains(key) { return key }
        lock.lock(); defer { lock.unlock() }
        let c = current()
        if loaded?.code != c { loaded = (c, table(for: c)) }
        #if DEBUG
        if let f = missingFile, c != "en", loaded?.table[key] == nil, missed.insert(key).inserted { try? missed.sorted().joined(separator: "\n§\n").write(toFile: f, atomically: true, encoding: .utf8) }
        #endif
        return loaded?.table[key] ?? plain(key)
    }

    /// "Cut##menu": the same English word with another meaning, told apart after ##, which nobody sees.
    private static func plain(_ key: String) -> String { key.range(of: "##").map { String(key[..<$0.lowerBound]) } ?? key }

    private static let lock = NSLock()
    private static var loaded: (code: String, table: [String: String])?
    private static var picked: String?
    private static var watching: NSObjectProtocol?

    /// Call with the lock held.
    /// The code a picked language stands for: itself, or the Mac's own for "system"; English for one there is no file for.
    static func resolve(_ want: String) -> String {
        let known = languages.map(\.code)
        return want == "system" ? (Locale.preferredLanguages.lazy.compactMap { l in known.first { l.hasPrefix($0) } }.first ?? "en")
                                : (known.contains(want) ? want : "en")
    }

    /// What was picked in Settings, unless this copy's language is fixed; English when nothing was.
    static func wanted(fixed: String?, picked: String?) -> String { resolve(fixed ?? picked ?? standard) }

    private static func current() -> String {
        if watching == nil {
            watching = NotificationCenter.default.addObserver(forName: UserDefaults.didChangeNotification, object: nil, queue: nil) { _ in
                lock.lock(); picked = nil; lock.unlock()
            }
        }
        if let picked { return picked }
        let c = wanted(fixed: fixed, picked: UserDefaults.standard.string(forKey: preferenceKey))
        picked = c
        return c
    }

    static func table(for code: String) -> [String: String] {
        guard code != "en" else { return [:] }
        var url = Bundle.main.url(forResource: code, withExtension: "json", subdirectory: "Locales")
        #if DEBUG
        if url == nil {
            // A development build runs next to the project's Resources. Debug only, as in Bible.swift.
            let here = URL(fileURLWithPath: #filePath)
            url = here.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
                .deletingLastPathComponent().appendingPathComponent("Resources/Locales/\(code).json")
        }
        #endif
        guard let url, let data = try? Data(contentsOf: url),
              let table = try? JSONDecoder().decode([String: String].self, from: data) else { return [:] }
        return table
    }
}
