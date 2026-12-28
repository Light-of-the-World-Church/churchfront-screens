import AppKit

// Our addition (not in Churchfront Screens): the parts of a song in Bulgarian. A group may be called "Куплет 2" or "Verse 2":
// both get the same color, the same key on the keyboard and answer to the same commands and guide calls.

enum SongParts {
    /// Longer words first, so "предприпев" isn't taken for something else.
    static let words: [(bg: String, en: String)] = [
        ("предприпев", "Pre-Chorus"), ("пред-припев", "Pre-Chorus"), ("пред припев", "Pre-Chorus"), ("куплет", "Verse"), ("строфа", "Verse"),
        ("припев", "Chorus"), ("рефрен", "Refrain"), ("мост", "Bridge"), ("бридж", "Bridge"), ("таг", "Tag"), ("интро", "Intro"),
        ("въведение", "Intro"), ("аутро", "Outro"), ("финал", "Ending"), ("край", "Ending"), ("интерлюдия", "Interlude"),
        ("инструментал", "Instrumental"), ("заглавие", "Title"), ("писание", "Scripture"), ("точка", "Point"),
    ]

    /// "Куплет 2" as "Verse 2"; any other name as it is.
    static func english(_ name: String) -> String {
        let n = name.trimmingCharacters(in: .whitespaces), low = n.lowercased()
        for w in words where low.hasPrefix(w.bg) {
            let rest = low.dropFirst(w.bg.count)
            // The word alone or with a number after it: "Крайъгълен камък" is a name, not an ending.
            guard rest.first.map({ !$0.isLetter }) ?? true else { continue }
            return w.en + n.dropFirst(w.bg.count)
        }
        return n
    }

    /// The name a new part gets, in the app's language.
    static func local(_ english: String) -> String {
        guard L10n.code == "bg" else { return english }
        return words.first { $0.en == english }.map { $0.bg.prefix(1).uppercased() + $0.bg.dropFirst() } ?? english
    }

    /// Whether a group is the part asked for by name, whichever of the two languages each is in.
    static func same(_ group: String, _ asked: String) -> Bool {
        group.caseInsensitiveCompare(asked) == .orderedSame || english(group).caseInsensitiveCompare(english(asked)) == .orderedSame
    }
    static func starts(_ group: String, _ asked: String) -> Bool {
        group.lowercased().hasPrefix(asked.lowercased()) || english(group).lowercased().hasPrefix(english(asked).lowercased())
    }
}

extension NSEvent {
    /// The key as on a Latin keyboard, so C is C with the Bulgarian layout on too.
    var latinKey: String? {
        if let c = charactersIgnoringModifiers?.lowercased(), c.count == 1, c.unicodeScalars.allSatisfy(\.isASCII) { return c }
        return Self.latin[keyCode]
    }
    private static let latin: [UInt16: String] = [0: "a", 11: "b", 8: "c", 2: "d", 14: "e", 3: "f", 5: "g", 4: "h", 34: "i", 38: "j", 40: "k", 37: "l", 46: "m",
                                                  45: "n", 31: "o", 35: "p", 12: "q", 15: "r", 1: "s", 17: "t", 32: "u", 9: "v", 13: "w", 7: "x", 16: "y", 6: "z"]
}
