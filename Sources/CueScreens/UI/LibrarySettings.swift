import SwiftUI
import AppKit

/// Settings, Library and Backups: where the library is, its automatic backups (slides and
/// settings only, never media), and media that's missing or kept somewhere temporary.
struct LibrarySettings: View {
    @State private var backups = Backups.shared
    @State private var restoring: Backups.Entry?
    @State private var missing: [MediaCheck.Item] = []
    @State private var temporary: [MediaCheck.Item] = []
    @State private var note: String?
    var store = Store.shared

    private static let when: DateFormatter = AppFormat.formatter(AppFormat.datePattern() + ", " + AppFormat.timePattern())

    var body: some View {
        Form {
            Section(L10n.t("Library")) {
                LabeledContent(L10n.t("Folder")) {
                    Button(store.root.path) { NSWorkspace.shared.activateFileViewerSelecting([store.root]) }.buttonStyle(.link)
                }
                if Store.openedWithoutSaving {
                    Label(L10n.t("Opened without saving: another Mac had this library open. Changes here aren't saved."), systemImage: "lock")
                        .foregroundStyle(Signal.warning)
                }
                HStack {
                    Button(L10n.t("Move Library…")) { moveLibrary() }
                    Button(L10n.t("Open Another Library…")) { openLibrary() }
                    if LibraryLocation.isCustom { Button(L10n.t("Use \(LibraryLocation.defaultName)")) { switchTo(nil, why: L10n.t("use the library in \(LibraryLocation.defaultName)")) } }
                }
                Text(L10n.t("Slides and settings live here. Pictures, videos and sounds stay where they are (your media folders) and are linked, so the library stays small. A library in a OneDrive or Dropbox folder is copied off this Mac too; open it on one Mac at a time (\(AppIdentity.name) warns if another has it open)."))
                    .font(.caption).foregroundStyle(.secondary)
            }

            Section {
                LabeledContent(L10n.t("Last backup")) {
                    Text(backups.entries.first.map { Self.when.string(from: $0.date) } ?? L10n.t("None yet"))
                }
                HStack {
                    Button(L10n.t("Back up now")) { backups.backUp(note: L10n.t("by hand")); note = L10n.t("Backed up.") }
                    Button(L10n.t("Show backups in Finder")) {
                        try? FileManager.default.createDirectory(at: backups.folder, withIntermediateDirectories: true)
                        NSWorkspace.shared.activateFileViewerSelecting([backups.folder])
                    }.buttonStyle(.link)
                }
                if let e = backups.lastError { Text(e).font(.caption).foregroundStyle(Signal.warning) }
                ForEach(backups.entries.prefix(10)) { e in
                    HStack {
                        Text(Self.when.string(from: e.date))
                        Text(L10n.t("\(e.presentations) presentations") + (e.note.isEmpty || e.note == "daily" ? "" : ", \(e.note)"))
                            .font(.caption).foregroundStyle(.secondary)
                        Spacer()
                        Button(L10n.t("Restore…")) { restoring = e }
                    }
                }
                if backups.entries.count > 10 { Text(L10n.t("\(backups.entries.count - 10) older in Finder.")).font(.caption).foregroundStyle(.secondary) }
                Text(L10n.t("Every day \(AppIdentity.name) saves a copy of your slides and settings (not media), keeping the last \(Backups.keep). Restoring makes a backup of now first, and Edit > Undo takes it back. Screens keep their outputs."))
                    .font(.caption).foregroundStyle(.secondary)
            } header: { Text(L10n.t("Backups")) }

            Section {
                if missing.isEmpty {
                    Label(L10n.t("Every media file is where the library expects it."), systemImage: "checkmark.circle").foregroundStyle(Signal.success)
                } else {
                    ForEach(missing) { m in row(m, missing: true) }
                }
                if !temporary.isEmpty {
                    Text(L10n.t("In Downloads or on the Desktop, where they're easy to clean up by mistake:")).font(.caption).foregroundStyle(.secondary)
                    ForEach(temporary) { m in row(m, missing: false) }
                }
                HStack {
                    Button(L10n.t("Check again")) { check() }
                    if let n = note { Text(n).font(.caption).foregroundStyle(.secondary) }
                }
            } header: { Text(L10n.t("Media") + (missing.isEmpty ? "" : L10n.t(": \(missing.count) missing"))) }
        }
        .formStyle(.grouped)
        .onAppear { backups.refresh(); check() }
        .confirmationDialog(L10n.t("Restore the backup from \(restoring.map { Self.when.string(from: $0.date) } ?? "")?"),
                            isPresented: Binding(get: { restoring != nil }, set: { if !$0 { restoring = nil } }), presenting: restoring) { e in
            Button(L10n.t("Restore")) {
                do {
                    let left = try backups.restore(e)
                    note = L10n.t("Restored. Edit > Undo takes it back.") + (left > 0 ? " " + L10n.t("Presentations that couldn't be read and were left out: \(left).") : "")
                } catch { note = L10n.t("Couldn't read that backup: \(error.localizedDescription)") }
                check()
            }
        } message: { e in
            Text(L10n.t("Your slides, playlists and settings go back to how they were then (\(e.presentations) presentations). A backup of now is made first. Media files aren't touched."))
        }
    }

    /// Who uses a file and where it is, on one line. Apart from `row` so older compilers can type-check the view.
    private static func usedBy(_ m: MediaCheck.Item) -> String {
        var t = L10n.t("Used by ") + m.usedBy.prefix(3).joined(separator: ", ")
        if m.usedBy.count > 3 { t += L10n.t(" and \(m.usedBy.count - 3) more") }
        return t + " · " + (m.path as NSString).deletingLastPathComponent
    }

    private func row(_ m: MediaCheck.Item, missing: Bool) -> some View {
        let where_ = Self.usedBy(m)
        return HStack(alignment: .firstTextBaseline) {
            Image(systemName: missing ? "exclamationmark.triangle.fill" : "tray.and.arrow.down")
                .foregroundStyle(missing ? Signal.warning : Signal.inkMuted)
            VStack(alignment: .leading, spacing: 2) {
                Text((m.path as NSString).lastPathComponent).lineLimit(1)
                Text(where_)
                    .font(.caption).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
            }
            Spacer()
            if missing {
                Button(L10n.t("Locate…")) { locate(m) }
            } else {
                Button(L10n.t("Move to media folder…")) { moveIn(m) }
            }
        }
    }

    // MARK: Library location

    private func pickFolder(_ message: String) -> URL? {
        let panel = NSOpenPanel()
        panel.message = message
        panel.canChooseFiles = false; panel.canChooseDirectories = true; panel.canCreateDirectories = true
        return panel.runModal() == .OK ? panel.url : nil
    }

    private func moveLibrary() {
        guard let folder = pickFolder(L10n.t("Choose where to keep your \(AppIdentity.name) library")) else { return }
        if LibraryLocation.isLibrary(folder) {
            return switchTo(folder, why: L10n.t("open the library already in \(folder.lastPathComponent) (yours here isn't copied)"))
        }
        let dest = LibraryLocation.moveTarget(in: folder)
        if dest.standardizedFileURL.path == store.root.standardizedFileURL.path { note = L10n.t("That's where the library already is."); return }
        if LibraryLocation.isLibrary(dest) {
            return switchTo(dest, why: L10n.t("open the library already in \(dest.path) (yours here isn't copied)"))
        }
        store.saveNow()
        do {
            try LibraryLocation.copyLibrary(from: store.root, to: dest)
        } catch {
            note = L10n.t("Couldn't copy the library: \(error.localizedDescription)")
            return
        }
        switchTo(dest, why: L10n.t("use the copy in \(dest.path). The library in \(store.root.path) stays as it is, as a spare"))
    }

    private func openLibrary() {
        guard let folder = pickFolder(L10n.t("Choose a folder with a \(AppIdentity.name) library in it (or an empty folder for a new library)")) else { return }
        // A library may be the folder itself or one inside it, under either name.
        let inside = [LibraryLocation.folderName, LibraryLocation.earlierFolderName].map { folder.appendingPathComponent($0) }
        let target = LibraryLocation.isLibrary(folder) ? folder : (inside.first(where: LibraryLocation.isLibrary) ?? folder)
        switchTo(target, why: LibraryLocation.isLibrary(target) ? L10n.t("open the library in \(target.path)") : L10n.t("start a new library in \(target.path)"))
    }

    /// Saves the choice and relaunches; the screens engine is replaced when it has the old library.
    private func switchTo(_ url: URL?, why: String) {
        let a = NSAlert()
        a.messageText = L10n.t("Relaunch \(AppIdentity.name)?")
        a.informativeText = L10n.t("\(AppIdentity.name) will relaunch to \(why). The screens go dark for a moment.")
        a.addButton(withTitle: L10n.t("Relaunch"))
        a.addButton(withTitle: L10n.t("Cancel"))
        guard a.runModal() == .alertFirstButtonReturn else { return }
        store.saveNow()
        LibraryLocation.set(url)
        LibraryLock.release()
        ScreensEngineLink.relaunch()
    }

    private func check() {
        missing = MediaCheck.missing()
        temporary = MediaCheck.temporary()
    }

    private func locate(_ m: MediaCheck.Item) {
        let panel = NSOpenPanel()
        panel.message = L10n.t("Find \((m.path as NSString).lastPathComponent)")
        panel.canChooseDirectories = false
        if let f = MediaCheck.mainFolder { panel.directoryURL = f }
        guard panel.runModal() == .OK, let url = panel.url else { return }
        MediaCheck.relink(m.path, to: url.path)
        note = L10n.t("Linked \(url.lastPathComponent).")
        check()
    }

    private func moveIn(_ m: MediaCheck.Item) {
        let panel = NSOpenPanel()
        panel.message = L10n.t("Choose the folder to move \((m.path as NSString).lastPathComponent) into")
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        if let f = MediaCheck.mainFolder { panel.directoryURL = f }
        guard panel.runModal() == .OK, let folder = panel.url else { return }
        do {
            let new = try MediaCheck.move(m.path, into: folder)
            note = L10n.t("Moved to \((new as NSString).deletingLastPathComponent).")
        } catch {
            note = L10n.t("Couldn't move it: \(error.localizedDescription)")
        }
        check()
    }
}

