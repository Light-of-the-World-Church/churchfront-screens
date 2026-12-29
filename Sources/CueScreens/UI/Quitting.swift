import AppKit
import SwiftUI

// Quitting with a panel open, and the operator window's close button. After Daniel Barkho's copy (danielb56, f8a7f1b).

/// AppKit won't quit an app while a panel (Import, Bible, a question) is open over one of its windows, and says nothing
/// about it: Command-Q and Quit in the Dock both look broken. The app asks before it quits, so a panel needn't hold it
/// open. (NSWindow.preventsApplicationTerminationWhenModal in Apple's documentation.)
@MainActor
enum Quitting {
    static func watch() {
        NotificationCenter.default.addObserver(forName: NSWindow.willBeginSheetNotification, object: nil, queue: .main) { note in
            guard let window = note.object as? NSWindow else { return }
            // The notice comes just before the panel is attached.
            DispatchQueue.main.async { MainActor.assumeIsolated { release(window) } }
        }
    }

    static func release(_ window: NSWindow) {
        for sheet in window.sheets { sheet.preventsApplicationTerminationWhenModal = false; release(sheet) }
    }

    /// The close button of the operator window, which quits the app: the question comes first, so Cancel leaves the
    /// window as it was.
    static func askOnClose(_ window: NSWindow) {
        guard let button = window.standardWindowButton(.closeButton) else { return }
        button.target = CloseAnswer.shared
        button.action = #selector(CloseAnswer.quit)
    }

    /// A panel is open over a window, so quitting closes it unfinished.
    static var panelOpen: Bool { NSApp.windows.contains { $0.attachedSheet != nil } }
}

@MainActor
final class CloseAnswer: NSObject {
    static let shared = CloseAnswer()
    @objc func quit(_ sender: Any?) { NSApp.terminate(nil) }
}

/// Put behind the operator window's contents: its close button asks to quit, and the window stays until the answer.
struct CloseAsks: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { Finder() }
    func updateNSView(_ view: NSView, context: Context) {}

    final class Finder: NSView {
        private var watching: NSObjectProtocol?
        override func viewDidMoveToWindow() {
            if let watching { NotificationCenter.default.removeObserver(watching) }
            watching = nil
            guard let window else { return }
            Quitting.askOnClose(window)
            // Full screen can make the window's buttons again.
            watching = NotificationCenter.default.addObserver(forName: NSWindow.didBecomeKeyNotification, object: window, queue: .main) { [weak window] _ in
                MainActor.assumeIsolated { if let window { Quitting.askOnClose(window) } }
            }
        }
    }
}
