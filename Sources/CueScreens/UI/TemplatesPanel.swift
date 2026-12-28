import SwiftUI

// Our addition (not in Churchfront Screens): the templates of the show (`SlideTemplate`), as pictures: put one on this slide
// or on every slide, keep the slide's own look as a new one, rename and delete.
struct TemplatesPanel: View {
    @Binding var presentation: Presentation
    @Binding var slide: Slide
    var store = Store.shared
    @State private var newName = ""
    @State private var find = ""
    @State private var renaming: UUID? = nil
    @State private var note = ""

    private var shown: [(folder: String, items: [SlideTemplate])] {
        let q = find.trimmingCharacters(in: .whitespaces)
        let all = store.show.slideTemplates.filter { q.isEmpty || $0.name.localizedCaseInsensitiveContains(q) || $0.folder.localizedCaseInsensitiveContains(q) }
        var order: [String] = []
        for t in all where !order.contains(t.folder) { order.append(t.folder) }
        return order.map { f in (f, all.filter { $0.folder == f }) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Caps(L10n.t("Templates"))
                Spacer()
                if store.show.slideTemplates.count > 8 { TextField(L10n.t("Find"), text: $find).textFieldStyle(.roundedBorder).frame(width: 140) }
            }
            Text(L10n.t("A template is a whole slide's look: every box, font, shape and color. The words stay."))
                .font(Signal.sans(11)).foregroundStyle(Signal.inkSubtle)
            HStack {
                TextField(L10n.t("Name for this slide's look"), text: $newName).textFieldStyle(.roundedBorder).onSubmit(keep)
                Button(L10n.t("Keep as template"), action: keep).disabled(newName.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            Button(L10n.t("Use this slide's look on every slide")) {
                let t = SlideTemplate(name: "", slide: SlideTemplate.look(of: slide)), here = slide.id
                let others = Set(presentation.groups.flatMap(\.slides).filter { $0.id != here && $0.elements.contains { $0.kind == .text && !$0.text.isEmpty } }.map(\.id))
                presentation.apply(t, only: others)
                note = L10n.t("Every slide of \(presentation.name) has it. Command-Z takes it back.")
            }
            .help(L10n.t("Lays every slide's words out as they are on this one"))
            if !note.isEmpty { Text(L10n.t(note)).font(Signal.sans(11)).foregroundStyle(Signal.accent) }
            Divider()
            if store.show.slideTemplates.isEmpty {
                Text(L10n.t("No templates yet. Keep this slide's look, or bring ProPresenter's themes in from the Import window."))
                    .font(Signal.bodySm).foregroundStyle(Signal.inkMuted).fixedSize(horizontal: false, vertical: true)
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(shown, id: \.folder) { f in
                        if !f.folder.isEmpty { Text(f.folder).font(Signal.sans(12, .semibold)) }
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 170), spacing: 10)], alignment: .leading, spacing: 10) {
                            ForEach(f.items) { card($0) }
                        }
                    }
                }
            }
            .frame(minHeight: store.show.slideTemplates.isEmpty ? 0 : 240, maxHeight: 420)
        }
        .padding(16).frame(width: 580)
    }

    private func card(_ t: SlideTemplate) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Button { use(t) } label: {
                let d = t.slide.designSize
                CanvasFit(canvas: d, background: .black) {
                    SlideCanvas(slide: t.sample, theme: store.defaultTheme, drawThemeBackground: false).environment(\.wordsCanvas, d)
                }
                    .aspectRatio(d.width / d.height, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 4))
                    .overlay(RoundedRectangle(cornerRadius: 4).stroke(Signal.line))
            }
            .buttonStyle(.plain).help(L10n.t("Put it on this slide"))
            HStack(spacing: 4) {
                if renaming == t.id {
                    TextField("", text: Binding(get: { t.name }, set: { n in edit(t.id) { $0.name = n } })).textFieldStyle(.roundedBorder).onSubmit { renaming = nil }
                } else {
                    Text(t.name).lineLimit(1).font(Signal.sans(11))
                }
                Spacer()
                Menu {
                    Button(L10n.t("Use on this slide")) { use(t) }
                    Button(L10n.t("Use on every slide")) { presentation.apply(t); note = L10n.t("Every slide of \(presentation.name) has \(t.name). Command-Z takes it back.") }
                    Divider()
                    Button(L10n.t("Update it from this slide")) { let s = SlideTemplate.look(of: slide); edit(t.id) { $0.slide = s } }
                    Button(renaming == t.id ? L10n.t("Finish renaming") : L10n.t("Rename")) { renaming = renaming == t.id ? nil : t.id }
                    Button(L10n.t("Delete"), role: .destructive) { store.editShow { $0.slideTemplates.removeAll { $0.id == t.id } } }
                } label: { Image(systemName: "ellipsis.circle") }
                .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
            }
        }
    }

    private func use(_ t: SlideTemplate) { slide = t.applied(to: slide); note = L10n.t("This slide has \(t.name). Command-Z takes it back.") }

    private func keep() {
        let n = newName.trimmingCharacters(in: .whitespaces)
        guard !n.isEmpty else { return }
        let t = SlideTemplate(name: n, folder: L10n.t("Ours"), slide: SlideTemplate.look(of: slide))
        store.editShow { $0.slideTemplates.append(t) }
        newName = ""; note = L10n.t("\(n) is kept.")
    }

    private func edit(_ id: UUID, _ f: (inout SlideTemplate) -> Void) {
        store.editShow { s in if let i = s.slideTemplates.firstIndex(where: { $0.id == id }) { f(&s.slideTemplates[i]) } }
    }
}

/// The button that opens them, for either editor.
struct TemplatesButton: View {
    @Binding var presentation: Presentation
    @Binding var slide: Slide
    @State private var open = false
    var body: some View {
        Button { open.toggle() } label: { Label(L10n.t("Templates"), systemImage: "rectangle.stack") }
            .fixedSize().help(L10n.t("Whole-slide looks: put one on this slide or on every slide, or keep this one"))
            .popover(isPresented: $open, arrowEdge: .bottom) { TemplatesPanel(presentation: $presentation, slide: $slide) }
    }
}
