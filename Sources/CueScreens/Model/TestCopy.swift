// Our addition (not in Churchfront Screens).
import AppKit

/// A copy of the app run by a self-test, told by a CUESCREENS_<NAME>TEST variable. It works beside the copy the operator has open, so it stays
/// out of sight and out of the way: no icon in the Dock, no menu bar, windows nobody sees or clicks, and it never answers for the open app.
enum TestCopy {
    static let on = ProcessInfo.processInfo.environment.keys.contains { $0.hasPrefix("CUESCREENS_") && $0.hasSuffix("TEST") }

    /// CUESCREENS_HIDDEN=1: the app as it always is, only unseen, to try from outside what a test copy leaves alone (the Claude connector).
    static let unseen = on || ProcessInfo.processInfo.environment["CUESCREENS_HIDDEN"] != nil

    /// Every window is made clear before it is first drawn, whoever opens it.
    @MainActor static func hide() {
        NSApp.setActivationPolicy(.accessory)
        let o = CFRunLoopObserverCreateWithHandler(nil, CFRunLoopActivity.beforeWaiting.rawValue, true, 0) { _, _ in
            MainActor.assumeIsolated { for w in NSApp.windows where w.alphaValue != 0 && isOnAScreen(w) { w.alphaValue = 0; w.ignoresMouseEvents = true } }
        }
        CFRunLoopAddObserver(CFRunLoopGetMain(), o, .commonModes)
    }

    /// A test's own window placed beyond every display is unseen already. It keeps its alpha: macOS lays out a clear window only now and then,
    /// and a check that measures scrolling would measure that.
    @MainActor static func isOnAScreen(_ w: NSWindow) -> Bool { NSScreen.screens.contains { $0.frame.intersects(w.frame) } }
}
