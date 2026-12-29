/// Changed from Churchfront Screens: this copy has its own name, mark, bundle id and library folder. "Churchfront" is a registered
/// trademark of Churchfront LLC, which the Apache 2.0 license doesn't let a changed copy carry.
public enum AppIdentity {
    /// Shown in windows, menus and messages.
    public static let name = "Светлина - Екрани"
    /// Its English name, for the places that take only plain letters: network names, web requests, folders.
    public static let latin = "Screens"
    public static let bundleID = "bg.svetlina.screens"
    /// Its bundle id until 29 December 2026, when the English name was Ekrani. Settings and saved keys come over from it once (Migration).
    public static let earlierBundleID = "bg.ekrani.app"
    /// The Claude connector's own name and version, the same as in Connector/manifest.json. Raise the version whenever the connector changes:
    /// Settings then says that the one in Claude is an older one.
    public static let connector = "screens"
    public static let connectorVersion = "0.3.1"
    /// The folder in Application Support where the open app says how to reach it. Its own, so this app and Churchfront Screens can both be on
    /// one Mac without answering for each other. What Churchfront's other apps read (Sync, Director, Lights, the clipboard) keeps their names.
    public static let supportFolder = latin
    /// What this app is built on. Keep it in About and in Settings: the license asks for the notice, and it is only fair.
    public static let basis = "Churchfront Screens"
    public static let basisURL = "https://github.com/Churchfront/churchfront-screens"
}
