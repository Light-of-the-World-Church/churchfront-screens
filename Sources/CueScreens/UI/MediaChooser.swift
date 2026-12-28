// Our addition (not in Churchfront Screens): one file picked from the media bin. The menus listed every file in the bin and were made again at each
// change on the screens; with the 4790 of our church that held the window for a quarter of a second, and nobody finds a name in such a menu.
import AppKit
import SwiftUI

@MainActor enum MediaChooser {
    static let seen: Set<MediaKind> = [.image, .video], shown = Set(MediaKind.allCases).subtracting([.audio]), any = Set(MediaKind.allCases)

    /// The bin's files of these kinds, in its own order, whose names have every word of the search.
    static func list(_ all: [MediaRef], _ kinds: Set<MediaKind>, _ search: String) -> [MediaRef] {
        let words = search.split(separator: " ")
        return all.filter { m in kinds.contains(m.kind) && words.allSatisfy { m.name.localizedCaseInsensitiveContains($0) } }
    }

    /// Asks on the window in front; nothing happens when it is cancelled.
    static func open(_ kinds: Set<MediaKind>, on window: NSWindow? = nil, then use: @escaping (MediaRef) -> Void) {
        guard let parent = window ?? NSApp.keyWindow ?? NSApp.mainWindow else { return }
        let panel = NSPanel(contentRect: CGRect(x: 0, y: 0, width: 480, height: 560), styleMask: [.titled, .resizable], backing: .buffered, defer: false)
        panel.isReleasedWhenClosed = false
        panel.contentMinSize = CGSize(width: 380, height: 300)
        panel.contentView = NSHostingView(rootView: MediaChooserView(kinds: kinds) { m in
            parent.endSheet(panel)
            DispatchQueue.main.async { panel.contentView = nil; if let m { use(m) } }
        })
        panel.alphaValue = parent.alphaValue         // the self test's window can't be seen
        parent.beginSheet(panel)
    }
}

struct MediaChooserView: View {
    var kinds: Set<MediaKind>
    var done: (MediaRef?) -> Void
    var store = Store.shared
    var library = MediaLibrary.shared
    @State var search = ""
    @State private var place: UUID?              // a collection; nil is the whole bin
    @FocusState private var typing: Bool

    private var here: [MediaRef] {
        guard let c = store.show.mediaCollections.first(where: { $0.id == place }) else { return store.show.media }
        let by = Dictionary(store.show.media.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        return c.items.compactMap { by[$0] }
    }

    var body: some View {
        let list = MediaChooser.list(here, kinds, search)
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                TextField(L10n.t("Search"), text: $search).textFieldStyle(.roundedBorder).focused($typing)
                    .onSubmit { if !search.isEmpty, let m = list.first { done(m) } }
                if !store.show.mediaCollections.isEmpty {
                    Picker("", selection: $place) {
                        Text(L10n.t("Media bin")).tag(UUID?.none)
                        Divider()
                        ForEach(store.show.mediaCollections) { Text($0.name).tag(Optional($0.id)) }
                    }
                    .labelsHidden().frame(width: 170)
                }
            }
            .padding(12)
            Hairline()
            if list.isEmpty {
                Text(search.isEmpty ? L10n.t("Nothing here yet") : L10n.t("Nothing called \"\(search)\" here")).font(Signal.sans(12)).foregroundStyle(Signal.inkSubtle)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView { LazyVStack(spacing: 0) { ForEach(list) { row($0) } } }
            }
            Hairline()
            HStack {
                Text(L10n.t("\(list.count) files")).font(Signal.mono(11)).foregroundStyle(Signal.inkSubtle)
                Spacer()
                Button(L10n.t("Cancel")) { done(nil) }.keyboardShortcut(.cancelAction)
            }
            .padding(12)
        }
        .frame(minWidth: 380, maxWidth: .infinity, minHeight: 300, maxHeight: .infinity)
        .background(Signal.surface)
        .onAppear { typing = true }
    }

    private func row(_ m: MediaRef) -> some View {
        Button { done(m) } label: {
            HStack(spacing: 10) {
                ZStack {
                    if m.kind == .color { (RGBA(hex: m.path) ?? .black).color }
                    else if let img = library.thumb(m) { Color.black; Image(nsImage: img).resizable().aspectRatio(contentMode: .fit) }
                    else { Color.black; Image(systemName: m.kind == .audio ? "speaker.wave.2" : m.kind == .video ? "film" : "photo").font(.system(size: 11)).foregroundStyle(Signal.inkSubtle) }
                }
                .frame(width: 64, height: 36).clipShape(RoundedRectangle(cornerRadius: 3))
                Text(m.name).font(Signal.sans(12)).foregroundStyle(Signal.ink).lineLimit(2).truncationMode(.middle)
                Spacer(minLength: 8)
                if let d = library.duration(m) { Text(MediaLibrary.time(d)).font(Signal.mono(11)).foregroundStyle(Signal.inkSubtle) }
            }
            .padding(.horizontal, 12).frame(height: 44).contentShape(Rectangle())
        }
        .buttonStyle(.plain).help(m.path)
    }
}

/// The file in use by name; a click offers the bin, and none where that is allowed.
struct BinPicker: View {
    @Binding var media: MediaRef?
    var kinds: Set<MediaKind>
    var none = true
    var body: some View {
        Menu(media?.name ?? L10n.t("None")) {
            if none { Button(L10n.t("None")) { media = nil } }
            Button(L10n.t("From the media bin…")) { MediaChooser.open(kinds) { media = $0 } }
        }
    }
}
