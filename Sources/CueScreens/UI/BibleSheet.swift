import SwiftUI
import UniformTypeIdentifiers

/// The Bible: type a reference, see the verses, make
/// slides, with no setup.
struct BibleSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var reference = ""
    @State private var verseNumbers = false
    @State private var maxChars = 220.0
    @State private var note: String?
    @FocusState private var focused: Bool
    var store = Store.shared
    /// Ours: any translation the church added, not only King James.
    var shelf = BibleShelf.shared
    @State private var reading = false
    @State private var problem: String?

    private var lookup: Result<[Bible.Passage], Error> {
        Result { try shelf.current.passages(reference) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text(L10n.t("Bible")).font(Signal.heading)
                Spacer()
                if reading { ProgressView().controlSize(.small) }
                Menu(shelf.current.translation) {
                    ForEach(shelf.all, id: \.abbreviation) { b in
                        Button { shelf.current = b } label: {
                            if b === shelf.current { Label("\(b.translation) (\(b.abbreviation))", systemImage: "checkmark") } else { Text("\(b.translation) (\(b.abbreviation))") }
                        }
                    }
                    Divider()
                    Button(L10n.t("Add a Bible...")) { addBible() }
                    if shelf.current.file != nil { Button(L10n.t("Remove \(shelf.current.translation)...")) { removeBible() } }
                }
                .fixedSize().disabled(reading)
                .help(L10n.t("The translation the verses come from. Add any Bible your church may use: OSIS, USFX, Zefania, OpenSong, USFM or text with a reference on every line."))
            }
            if let problem { Text(problem).font(Signal.bodySm).foregroundStyle(Signal.warning).fixedSize(horizontal: false, vertical: true) }
            TextField(L10n.t("John 3:16, Psalm 23, 1 Cor 13:4-7; Matthew 11:28-30"), text: $reference)
                .textFieldStyle(.roundedBorder).font(Signal.sans(16)).focused($focused)
                .onSubmit { make(addToService: false, show: false) }
            HStack(spacing: 16) {
                Toggle(L10n.t("Verse numbers"), isOn: $verseNumbers).toggleStyle(.checkbox)
                HStack(spacing: 6) {
                    Text(L10n.t("Words a slide"))
                    Slider(value: $maxChars, in: 100...420, step: 20).frame(width: 140)
                    Text(maxChars < 180 ? L10n.t("Fewer") : (maxChars > 300 ? L10n.t("More") : L10n.t("Standard"))).foregroundStyle(Signal.inkMuted)
                }
            }
            .font(Signal.bodySm)

            preview.frame(minHeight: 260, maxHeight: 380)

            if let note { Text(note).font(Signal.bodySm).foregroundStyle(Signal.inkMuted) }
            HStack(spacing: 10) {
                Button(L10n.t("Close")) { dismiss() }
                Spacer()
                Button(L10n.t("Show now")) { make(addToService: false, show: true) }.disabled(!ok)
                Button(L10n.t("Add to service")) { make(addToService: true, show: false) }.disabled(!ok)
                Button(L10n.t("Make slides")) { make(addToService: false, show: false) }.keyboardShortcut(.defaultAction).disabled(!ok)
            }
        }
        .padding(20)
        .frame(width: 640)
        .onAppear { focused = true }
    }

    private var ok: Bool { if case .success = lookup, !reference.trimmingCharacters(in: .whitespaces).isEmpty { return true } else { return false } }

    @ViewBuilder private var preview: some View {
        if reference.trimmingCharacters(in: .whitespaces).isEmpty {
            Text(L10n.t("Type a reference. Book names can be short (jn, ps, 1 cor), and several passages go together with a semicolon."))
                .font(Signal.bodySm).foregroundStyle(Signal.inkSubtle)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        } else {
            switch lookup {
            case .failure(let e):
                Text(e.localizedDescription).font(Signal.bodySm).foregroundStyle(Signal.warning)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            case .success(let passages):
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        ForEach(Array(passages.enumerated()), id: \.offset) { _, p in
                            let slides = shelf.current.slides(for: p, maxChars: Int(maxChars), verseNumbers: verseNumbers)
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    LabelText(p.reference, size: 11).foregroundStyle(Signal.accent)
                                    Spacer()
                                    Text(L10n.t("\(p.verses.count) verse\(p.verses.count == 1 ? "" : "s"), \(slides.count) slide\(slides.count == 1 ? "" : "s")"))
                                        .font(Signal.sans(11)).foregroundStyle(Signal.inkSubtle)
                                }
                                ForEach(Array(slides.enumerated()), id: \.offset) { i, s in
                                    HStack(alignment: .top, spacing: 8) {
                                        Text("\(i + 1)").font(Signal.mono(11)).foregroundStyle(Signal.inkSubtle).frame(width: 18, alignment: .trailing)
                                        Text(s.text).font(Signal.sans(13)).fixedSize(horizontal: false, vertical: true)
                                    }
                                }
                            }
                        }
                    }
                    .padding(12)
                }
                .background(RoundedRectangle(cornerRadius: Signal.rSM).fill(Signal.surfaceSunken))
            }
        }
    }

    private func addBible() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true; panel.canChooseFiles = true
        panel.message = L10n.t("Choose a Bible: an OSIS, USFX, Zefania or OpenSong XML file, USFM (a folder or a zip), or text with a reference on every line.")
        guard panel.runModal() == .OK, let u = panel.url else { return }
        problem = nil; reading = true
        Task {
            // A whole Bible takes a few seconds to read; the show goes on meanwhile.
            let got = await Task.detached(priority: .utility) { Result { try BibleImport.read(u) } }.value
            reading = false
            switch got {
            case .failure(let e): problem = e.localizedDescription
            case .success(var f):
                guard let name = askForName(L10n.t("Name of this Bible"), L10n.t("\(f.books.count) books read. The name shows here; its first letters go under the verses."), f.translation) else { return }
                if name != f.translation { f.abbreviation = BibleImport.initials(name) }
                f.translation = name
                guard let short = askForName(L10n.t("Short name"), L10n.t("Printed after each reference, like KJV."), f.abbreviation) else { return }
                f.abbreviation = short
                do { try shelf.add(f) } catch { problem = error.localizedDescription }
            }
        }
    }

    private func removeBible() {
        let b = shelf.current, a = NSAlert()
        a.messageText = L10n.t("Remove \(b.translation)?")
        a.informativeText = L10n.t("Its file goes to the Trash. Slides already made from it stay.")
        a.addButton(withTitle: L10n.t("Remove")); a.addButton(withTitle: L10n.t("Cancel"))
        if a.runModal() == .alertFirstButtonReturn { shelf.remove(b) }
    }

    private func make(addToService: Bool, show: Bool) {
        guard case .success(let passages) = lookup else { return }
        let p = shelf.current.presentation(passages, maxChars: Int(maxChars), verseNumbers: verseNumbers)
        let saved = BibleTools.save(p, addToService: addToService)
        if show { Live.shared.perform(.triggerSlide(presentation: saved.id, index: 0)) }
        UIState.shared.presentationID = saved.id
        note = L10n.t("\(saved.name): \(saved.groups.reduce(0) { $0 + $1.slides.count }) slides") + (addToService ? L10n.t(", added to \(store.currentPlaylist?.name ?? "the service")") : "") + (show ? L10n.t(", on screen") : "") + "."
        if !show { dismiss() }
    }
}

/// Scripture for the assistant, text commands and the sheet.
@MainActor
enum BibleTools {
    typealias Outcome = AssistantTools.Outcome

    /// Saves a scripture presentation, reusing one with the same name.
    static func save(_ p: Presentation, addToService: Bool) -> Presentation {
        let store = Store.shared
        var p = p
        if let existing = store.presentations.first(where: { $0.name == p.name }) { p.id = existing.id }
        store.update(p)
        if addToService, let pl = store.currentPlaylist,
           !pl.items.contains(where: { if case .presentation(let id) = $0.kind { return id == p.id } else { return false } }) {
            store.editShow { s in
                if let i = s.playlists.firstIndex(where: { $0.id == pl.id }) { s.playlists[i].items.append(PlaylistItem(kind: .presentation(p.id))) }
            }
        }
        return p
    }

    nonisolated(unsafe) static let definitions: [[String: Any]] = [[
        "name": "bible", "eager_input_streaming": true,
        "description": """
            The King James Version is built in (public domain in most countries), and the church may have added others; \
            translation picks one by its short name, otherwise the one chosen in the Bible window is used. lookup returns the verses for a reference \
            ("John 3:16", "Psalm 23", "1 Cor 13:4-7; Matthew 11:28-30"). slides makes a scripture presentation \
            (a slide per screenful, the reference on each), optionally added to the upcoming service or shown now. \
            For a translation that isn't added, the church provides the text.
            """,
        "input_schema": ["type": "object", "properties": [
            "action": ["type": "string", "enum": ["lookup", "slides"]],
            "reference": ["type": "string"],
            "translation": ["type": "string", "description": "Short name of an added Bible, or KJV"],
            "name": ["type": "string", "description": "Presentation name; defaults to the reference"],
            "verse_numbers": ["type": "boolean"],
            "max_chars": ["type": "integer", "description": "About how many characters a slide holds; 220 by default"],
            "add_to_service": ["type": "boolean"],
            "show": ["type": "boolean"],
        ], "required": ["action", "reference"]],
    ]]

    static func run(_ input: [String: Any]) throws -> Outcome {
        let ref = input["reference"] as? String ?? ""
        let bible: Bible
        if let t = input["translation"] as? String, !t.isEmpty {
            guard let b = BibleShelf.shared.named(t) else {
                throw Bible.Problem(message: "There's no Bible called \(t) here. There is: " + BibleShelf.shared.all.map(\.abbreviation).joined(separator: ", ") + ".")
            }
            bible = b
        } else { bible = BibleShelf.shared.current }
        let passages = try bible.passages(ref)
        if input["action"] as? String == "slides" {
            let p = bible.presentation(passages, name: input["name"] as? String, maxChars: input["max_chars"] as? Int ?? 220,
                                           verseNumbers: input["verse_numbers"] as? Bool ?? false)
            let saved = save(p, addToService: input["add_to_service"] as? Bool ?? false)
            if input["show"] as? Bool ?? false { Live.shared.perform(.triggerSlide(presentation: saved.id, index: 0), source: "assistant") }
            let n = saved.groups.reduce(0) { $0 + $1.slides.count }
            return Outcome(text: "Made \(saved.name), \(n) slides.", summary: "Scripture: \(passages.map(\.reference).joined(separator: "; "))")
        }
        let text = passages.map { p in p.reference + " (\(bible.abbreviation))\n" + p.verses.map { "\($0.verse) \($0.text)" }.joined(separator: " ") }
        return Outcome(text: text.joined(separator: "\n\n"))
    }
}
