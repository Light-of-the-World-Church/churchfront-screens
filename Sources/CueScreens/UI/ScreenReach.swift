import AppKit
import SwiftUI

/// Counts displays coming and going, so what is drawn about them is drawn again when nothing else changes.
@MainActor
@Observable
final class DisplayWatch {
    static let shared = DisplayWatch()
    private(set) var changes = 0
    private init() {
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { DisplayWatch.shared.changes += 1 }
        }
    }
}

/// Whether a screen reaches anyone. One that is set up isn't the same as one that works: a projector can be unplugged,
/// and its dot stayed green. After Daniel Barkho's ScreenUse (danielb56, f8a7f1b).
enum ScreenReach: Equatable {
    case off, working
    /// Set up, but its display isn't there; the display's name.
    case missing(String)

    @MainActor static func of(_ s: ScreenConfig, outputsOn: Bool? = nil, connected: ((String) -> Bool)? = nil) -> ScreenReach {
        guard s.enabled, s.output != .none, outputsOn ?? Live.shared.showScreens else { return .off }
        if case .display(let stored) = s.output, !(connected ?? isConnected)(stored) { return .missing(DisplayInfo.name(of: stored)) }
        return .working
    }

    @MainActor static func isConnected(_ stored: String) -> Bool {
        _ = DisplayWatch.shared.changes
        return DisplayInfo.find(stored) != nil
    }

    /// What goes live reaches nobody in the room: the outputs are off, or every display is away. A library with no
    /// such screen set up yet isn't told so.
    @MainActor static func unseen(_ screens: [ScreenConfig]? = nil, outputsOn: Bool? = nil, connected: ((String) -> Bool)? = nil) -> Bool {
        let room = (screens ?? Store.shared.show.screens).filter { $0.role == .audience && $0.enabled && $0.output != .none }
        return !room.isEmpty && room.allSatisfy { of($0, outputsOn: outputsOn, connected: connected) != .working }
    }
}

/// The dot beside a screen's name: green when it works, amber when its display isn't there, grey when it is off.
struct ScreenDot: View {
    var screen: ScreenConfig
    var body: some View {
        let r = ScreenReach.of(screen)
        Circle().fill(r == .working ? Signal.success : r == .off ? Signal.inkSubtle : Signal.warning).frame(width: 6, height: 6).help(words(r))
    }
    private func words(_ r: ScreenReach) -> String {
        if case .missing(let name) = r { return L10n.t("\(name) isn't connected. Check its power and its cable; the slides come back by themselves.") }
        return r == .off ? L10n.t("Off") : L10n.t("Working")
    }
}

/// One line over the pictures while what is live reaches nobody in the room.
struct UnseenNotice: View {
    var live = Live.shared
    var body: some View {
        if live.currentSlide != nil || live.media != nil, ScreenReach.unseen() {
            HStack(spacing: 8) {
                Image(systemName: "eye.slash").foregroundStyle(Signal.warning)
                Text(live.showScreens ? L10n.t("Nobody sees this: the display isn't connected.") : L10n.t("Nobody sees this: the outputs are off."))
                    .font(Signal.sans(11, .semibold)).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                if !live.showScreens {
                    Button(L10n.t("Turn on")) { live.showScreens = true; OutputWindows.shared.sync() }.controlSize(.small)
                }
            }
            .padding(.horizontal, 12).padding(.vertical, 8)
            .background(Signal.warning.opacity(0.12))
        }
    }
}
