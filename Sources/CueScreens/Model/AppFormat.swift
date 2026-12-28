import Foundation

/// How the app shows times and dates: 12 or 24 hours, and how a date is written. Picked in Settings,
/// General. The formats follow the language the app shows (German dates are German even on an English Mac).
/// Stored times and file names keep their own fixed formats; only what a person reads uses these.
enum AppFormat {
    /// UserDefaults keys, shared with the Settings pickers.
    static let clockKey = "clockStyle"     // "system" (as macOS), "h24", "h12"
    static let dateKey = "dateStyle"       // "long" (Thursday, 3 December 2026), "short" (03.12.2026), "iso" (2026-12-03)

    static var clockStyle: String { UserDefaults.standard.string(forKey: clockKey) ?? "system" }
    static var dateStyle: String { UserDefaults.standard.string(forKey: dateKey) ?? "long" }

    /// The locale the app's text uses: the language's own, and for English the Mac's region ("16:04" and "28 December" in Europe).
    static var locale: Locale { Locale(identifier: ["de": "de_DE", "bg": "bg_BG"][L10n.code] ?? english) }
    static let english = L10n.isTest ? "en_US" : english(region: Locale.current.region?.identifier)
    /// A region macOS has no English for gets the British one.
    static func english(region: String?) -> String {
        let id = "en_" + (region ?? "US")
        return Locale.availableIdentifiers.contains(id) ? id : "en_GB"
    }
    /// Whether that locale writes the hours to 24.
    static var hours24: Bool { !timePattern().contains("a") }

    /// The date-format pattern for a clock: "HH:mm", "h:mm a", or the Mac's own pattern for the language.
    static func timePattern(seconds: Bool = false) -> String {
        switch clockStyle {
        case "h24": seconds ? "HH:mm:ss" : "HH:mm"
        case "h12": seconds ? "h:mm:ss a" : "h:mm a"
        default: DateFormatter.dateFormat(fromTemplate: seconds ? "jmmss" : "jmm", options: 0, locale: locale) ?? "H:mm"
        }
    }

    /// The date-format pattern for the chosen date style.
    static func datePattern() -> String {
        switch dateStyle {
        case "iso": "yyyy-MM-dd"
        case "short": "dd.MM.yyyy"
        default: DateFormatter.dateFormat(fromTemplate: "EEEEdMMMMy", options: 0, locale: locale) ?? "EEEE, d MMMM yyyy"
        }
    }

    static func formatter(_ pattern: String) -> DateFormatter {
        let f = DateFormatter()
        f.locale = locale
        f.dateFormat = pattern
        return f
    }

    static func time(_ d: Date, seconds: Bool = false) -> String { formatter(timePattern(seconds: seconds)).string(from: d) }
    static func date(_ d: Date) -> String { formatter(datePattern()).string(from: d) }
    static func dateTime(_ d: Date) -> String { date(d) + ", " + time(d) }
}
