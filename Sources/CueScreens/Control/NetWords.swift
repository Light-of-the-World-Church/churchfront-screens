// Our addition (not in Churchfront Screens): what went wrong on the network, in words a volunteer can act on.
import Foundation
import Network

enum NetWords {
    static func of(_ e: Error) -> String {
        guard let e = e as? NWError else { return e.localizedDescription }
        switch e {
        case .posix(let c):
            switch c {
            case .EADDRINUSE: return L10n.t("another program is using this port")
            case .EACCES, .EPERM: return L10n.t("macOS does not allow it (System Settings, Privacy, Local Network)")
            case .ECONNREFUSED: return L10n.t("nothing is listening there")
            case .EHOSTUNREACH, .ENETUNREACH, .EHOSTDOWN, .ENETDOWN: return L10n.t("that computer can't be reached")
            case .ETIMEDOUT: return L10n.t("no answer")
            default: return String(cString: strerror(c.rawValue))
            }
        case .dns: return L10n.t("there is no computer with that name")
        default: return e.localizedDescription
        }
    }
}
