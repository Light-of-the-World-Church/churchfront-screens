// Our addition (not in Churchfront Screens): the books of the Bible under one code each, so a reference typed in Bulgarian or English
// finds the same book in any translation, whatever the file calls it.
import Foundation

enum BibleBooks {
    struct Entry { var code, english, bulgarian: String; var short: [String]; var osis: [String] }

    /// In the usual order; the first 66 are the books every translation has.
    static let all: [Entry] = [
        e("GEN", "Genesis", "Битие", "бит,б", "Gen"), e("EXO", "Exodus", "Изход", "изх", "Exod"), e("LEV", "Leviticus", "Левит", "лев", "Lev"),
        e("NUM", "Numbers", "Числа", "чис,числ", "Num"), e("DEU", "Deuteronomy", "Второзаконие", "втор,вт", "Deut"),
        e("JOS", "Joshua", "Исус Навиев", "ис нав,исус навин,иисус навин,иисус навиев,навин,нав,исн", "Josh"),
        e("JDG", "Judges", "Съдии", "съд,книга съдии", "Judg"), e("RUT", "Ruth", "Рут", "руд", "Ruth"),
        e("1SA", "1 Samuel", "1 Царе", "1 цар,1 ц,1 самуил,1 сам", "1Sam"), e("2SA", "2 Samuel", "2 Царе", "2 цар,2 ц,2 самуил,2 сам", "2Sam"),
        e("1KI", "1 Kings", "3 Царе", "3 цар,3 ц", "1Kgs"), e("2KI", "2 Kings", "4 Царе", "4 цар,4 ц", "2Kgs"),
        e("1CH", "1 Chronicles", "1 Летописи", "1 лет,1 летописи,1 паралипоменон,1 пар", "1Chr"), e("2CH", "2 Chronicles", "2 Летописи", "2 лет,2 паралипоменон,2 пар", "2Chr"),
        e("EZR", "Ezra", "Ездра", "езд,1 ездра", "Ezra"), e("NEH", "Nehemiah", "Неемия", "неем,не", "Neh"), e("EST", "Esther", "Естир", "ест,есф,есфир", "Esth"),
        e("JOB", "Job", "Йов", "иов", "Job"), e("PSA", "Psalms", "Псалми", "пс,псалм,псалом,псал,псалтир,псалтирь", "Ps"),
        e("PRO", "Proverbs", "Притчи", "пр,прит,притчи соломонови,притч", "Prov"), e("ECC", "Ecclesiastes", "Еклисиаст", "екл,еклесиаст,екл,еклисиаст или проповедника", "Eccl"),
        e("SNG", "Song of Solomon", "Песен на песните", "песен,пес,пп,пнп,песн", "Song"), e("ISA", "Isaiah", "Исая", "ис,исаия", "Isa"),
        e("JER", "Jeremiah", "Еремия", "ер,ерем,йер,йеремия,иеремия", "Jer"), e("LAM", "Lamentations", "Плачът на Еремия", "пл,плач,плачът,плач еремиев,плачът на йеремия,плач иеремиев", "Lam"),
        e("EZK", "Ezekiel", "Езекиил", "ез,езек,йезекиил,иезекиил,йез", "Ezek"), e("DAN", "Daniel", "Даниил", "дан,данаил", "Dan"), e("HOS", "Hosea", "Осия", "ос", "Hos"),
        e("JOL", "Joel", "Йоил", "иоил", "Joel"), e("AMO", "Amos", "Амос", "ам", "Amos"), e("OBA", "Obadiah", "Авдий", "авд,авдия", "Obad"),
        e("JON", "Jonah", "Йона", "йон,иона,ион", "Jonah"), e("MIC", "Micah", "Михей", "мих,михея", "Mic"), e("NAM", "Nahum", "Наум", "на", "Nah"),
        e("HAB", "Habakkuk", "Авакум", "ав,авак", "Hab"), e("ZEP", "Zephaniah", "Софония", "соф", "Zeph"), e("HAG", "Haggai", "Агей", "аг", "Hag"),
        e("ZEC", "Zechariah", "Захария", "зах", "Zech"), e("MAL", "Malachi", "Малахия", "мал", "Mal"),
        e("MAT", "Matthew", "Матей", "мт,мат,матея,евангелие от матей,от матея", "Matt"), e("MRK", "Mark", "Марк", "мк,мар,марка,евангелие от марк,от марка", "Mark"),
        e("LUK", "Luke", "Лука", "лк,лук,евангелие от лука,от лука", "Luke"), e("JHN", "John", "Йоан", "йн,ин,иоан,иоана,йоана,евангелие от йоан,от иоана,от йоана", "John"),
        e("ACT", "Acts", "Деяния", "деян,дян,да,деяния на апостолите,деяния апостолски,деяния на светите апостоли", "Acts"), e("ROM", "Romans", "Римляни", "рим,римляните,послание към римляните", "Rom"),
        e("1CO", "1 Corinthians", "1 Коринтяни", "1 кор,1 коринтяните,1 послание към коринтяните", "1Cor"), e("2CO", "2 Corinthians", "2 Коринтяни", "2 кор,2 коринтяните,2 послание към коринтяните", "2Cor"),
        e("GAL", "Galatians", "Галатяни", "гал,галатяните,послание към галатяните", "Gal"), e("EPH", "Ephesians", "Ефесяни", "еф,ефес,ефесяните,послание към ефесяните", "Eph"),
        e("PHP", "Philippians", "Филипяни", "фил,фп,флп,филипяните,послание към филипяните", "Phil"), e("COL", "Colossians", "Колосяни", "кол,колосяните,послание към колосяните", "Col"),
        e("1TH", "1 Thessalonians", "1 Солунци", "1 сол,1 солунците,1 солуняни,1 солуняните,1 послание към солунците", "1Thess"), e("2TH", "2 Thessalonians", "2 Солунци", "2 сол,2 солунците,2 солуняни,2 солуняните,2 послание към солунците", "2Thess"),
        e("1TI", "1 Timothy", "1 Тимотей", "1 тим,1 тимотея,1 послание към тимотей", "1Tim"), e("2TI", "2 Timothy", "2 Тимотей", "2 тим,2 тимотея,2 послание към тимотей", "2Tim"),
        e("TIT", "Titus", "Тит", "тита,послание към тит", "Titus"), e("PHM", "Philemon", "Филимон", "флм,филим,филимона,послание към филимон", "Phlm"),
        e("HEB", "Hebrews", "Евреи", "евр,евреите,послание към евреите", "Heb"), e("JAS", "James", "Яков", "як,яковово,иаков,послание на яков", "Jas"),
        e("1PE", "1 Peter", "1 Петрово", "1 пет,1 петр,1 петър,1 пт,1 послание на петър", "1Pet"), e("2PE", "2 Peter", "2 Петрово", "2 пет,2 петр,2 петър,2 пт,2 послание на петър", "2Pet"),
        e("1JN", "1 John", "1 Йоаново", "1 йоан,1 йн,1 ин,1 иоан,1 иоаново,1 послание на йоан", "1John"), e("2JN", "2 John", "2 Йоаново", "2 йоан,2 йн,2 ин,2 иоан,2 иоаново,2 послание на йоан", "2John"),
        e("3JN", "3 John", "3 Йоаново", "3 йоан,3 йн,3 ин,3 иоан,3 иоаново,3 послание на йоан", "3John"), e("JUD", "Jude", "Юда", "юд,иуда,послание на юда", "Jude"),
        e("REV", "Revelation", "Откровение", "откр,отк,апокалипсис,откровение на йоан,откровение на иоан", "Rev"),
        // Books some translations add.
        e("TOB", "Tobit", "Товит", "тов", "Tob"), e("JDT", "Judith", "Юдит", "юдит,иудит", "Jdt"), e("ESG", "Esther (Greek)", "Естир (гръцки)", "", "EsthGr,AddEsth"),
        e("WIS", "Wisdom", "Премъдрост Соломонова", "прем,премъдрост", "Wis"), e("SIR", "Sirach", "Премъдрост на Исус, син Сирахов", "сир,сирах", "Sir"),
        e("BAR", "Baruch", "Варух", "вар", "Bar"), e("LJE", "Letter of Jeremiah", "Послание на Еремия", "", "EpJer"),
        e("1MA", "1 Maccabees", "1 Макавеи", "1 мак,1 макавейска", "1Macc"), e("2MA", "2 Maccabees", "2 Макавеи", "2 мак,2 макавейска", "2Macc"), e("3MA", "3 Maccabees", "3 Макавеи", "3 мак,3 макавейска", "3Macc"),
        e("1ES", "1 Esdras", "2 Ездра", "2 езд", "1Esd"), e("2ES", "2 Esdras", "3 Ездра", "3 езд", "2Esd"), e("MAN", "Prayer of Manasseh", "Молитва на Манасия", "", "PrMan"),
    ]
    private static func e(_ c: String, _ en: String, _ bg: String, _ short: String, _ osis: String) -> Entry {
        Entry(code: c, english: en, bulgarian: bg, short: short.split(separator: ",").map(String.init), osis: osis.split(separator: ",").map(String.init))
    }

    private static let byCode: [String: Entry] = Dictionary(all.map { ($0.code, $0) }, uniquingKeysWith: { a, _ in a })
    static func entry(_ code: String) -> Entry? { byCode[code] }

    /// Every way to write each book's name, folded, to its code. English short forms come first, then the Bulgarian ones.
    private static let names: [String: String] = {
        var d: [String: String] = [:]
        func add(_ s: String, _ c: String) { let k = fold(s); if !k.isEmpty, d[k] == nil { d[k] = c } }
        for b in all { add(b.code, b.code); add(b.english, b.code); add(b.bulgarian, b.code); b.short.forEach { add($0, b.code) }; b.osis.forEach { add($0, b.code) } }
        for (k, v) in english { if let c = all.first(where: { $0.english == v })?.code { d[k] = c } }
        return d
    }()

    /// The code for a name in either language: written out, short, or any start only one book has ("Галат").
    static func code(_ name: String, among codes: Set<String>? = nil) -> String? {
        let k = fold(name)
        guard !k.isEmpty else { return nil }
        if let c = names[k], codes?.contains(c) ?? true { return c }
        let hits = Set(names.filter { $0.key.hasPrefix(k) && (codes?.contains($0.value) ?? true) }.map(\.value))
        if hits.count == 1 { return hits.first }
        return k.hasPrefix("ps") || k.hasPrefix("пс") ? "PSA" : nil
    }

    /// Lower case, letters and numbers only, with "First", "II" and "Първо" as numbers.
    static func fold(_ s: String) -> String {
        var t = s.lowercased().trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "ѝ", with: "и")
        for (word, n) in [("iii ", "3"), ("ii ", "2"), ("i ", "1"), ("first ", "1"), ("second ", "2"), ("third ", "3"), ("първо ", "1"), ("второ ", "2"), ("трето ", "3"),
                          ("първа ", "1"), ("втора ", "2"), ("трета ", "3"), ("четвърта ", "4"), ("1-во ", "1"), ("2-ро ", "2"), ("3-то ", "3"), ("1-ва ", "1"), ("2-ра ", "2"), ("3-та ", "3"), ("4-та ", "4")] where t.hasPrefix(word) {
            t = n + t.dropFirst(word.count); break
        }
        return t.filter { $0.isLetter || $0.isNumber }
    }

    /// Common English short forms, beyond any unique start of a book's name.
    private static let english: [String: String] = [
        "gen": "Genesis", "ex": "Exodus", "exo": "Exodus", "lev": "Leviticus", "num": "Numbers", "deut": "Deuteronomy", "dt": "Deuteronomy",
        "josh": "Joshua", "judg": "Judges", "jdg": "Judges", "ps": "Psalms", "psa": "Psalms", "psalm": "Psalms", "pss": "Psalms",
        "prov": "Proverbs", "prv": "Proverbs", "eccl": "Ecclesiastes", "ecc": "Ecclesiastes", "qoh": "Ecclesiastes",
        "song": "Song of Solomon", "sos": "Song of Solomon", "songofsongs": "Song of Solomon", "canticles": "Song of Solomon",
        "isa": "Isaiah", "jer": "Jeremiah", "lam": "Lamentations", "ezek": "Ezekiel", "eze": "Ezekiel", "dan": "Daniel",
        "hos": "Hosea", "obad": "Obadiah", "jon": "Jonah", "mic": "Micah", "nah": "Nahum", "hab": "Habakkuk", "zeph": "Zephaniah",
        "hag": "Haggai", "zech": "Zechariah", "mal": "Malachi", "mt": "Matthew", "matt": "Matthew", "mk": "Mark", "mrk": "Mark",
        "lk": "Luke", "jn": "John", "jhn": "John", "rom": "Romans", "gal": "Galatians", "eph": "Ephesians", "phil": "Philippians",
        "php": "Philippians", "col": "Colossians", "tit": "Titus", "philem": "Philemon", "phm": "Philemon", "heb": "Hebrews",
        "jas": "James", "jude": "Jude", "rev": "Revelation", "revelations": "Revelation", "apoc": "Revelation", "actsoftheapostles": "Acts",
        "1sam": "1 Samuel", "2sam": "2 Samuel", "1kgs": "1 Kings", "2kgs": "2 Kings", "1chr": "1 Chronicles", "2chr": "2 Chronicles",
        "1cor": "1 Corinthians", "2cor": "2 Corinthians", "1thess": "1 Thessalonians", "2thess": "2 Thessalonians",
        "1tim": "1 Timothy", "2tim": "2 Timothy", "1pet": "1 Peter", "2pet": "2 Peter", "1jn": "1 John", "2jn": "2 John", "3jn": "3 John",
        "revelationofjohn": "Revelation", "revelationofjesuschrist": "Revelation",
    ]
}
