// Our addition (not in Churchfront Screens): Settings, Branding.
import SwiftUI
import UniformTypeIdentifiers

/// A church makes the app its own: name, mark, colour, greys, corners. Saved as it is changed and shown in the sample at the top; the app
/// itself takes it on at the next launch, so nothing changes colour under an operator's hands.
struct BrandSettings: View {
    var root = Store.shared.root
    @State private var draft = ChurchBrand.load(Store.shared.root)
    @State private var logo = ChurchBrand.logo(Store.shared.root)
    @State private var logoChanged = false
    @State private var refused: (key: WritableKeyPath<ChurchBrand, String?>, why: ChurchBrand.Verdict)?
    @State private var problem: String?

    /// Colours to start from. The first is the app's own.
    static let presets: [(name: String, hex: String?)] = [("Sky", nil), ("Blue", "#8FB4FF"), ("Violet", "#C3A6FF"), ("Orchid", "#F2A6E8"), ("Gold", "#EBC765"),
                                                          ("Olive", "#BFD67A"), ("Silver", "#E3E3E3")]

    private var locked: Bool { Store.readOnly }
    private var pending: Bool { draft != ChurchBrand.shown || logoChanged }

    var body: some View {
        Form {
            Section(L10n.t("Sample")) {
                BrandSample(brand: draft, logo: logo)
                HStack {
                    Text(pending ? L10n.t("Saved. The app takes it on when it is relaunched.") : L10n.t("This is how the app looks now."))
                        .font(.caption).foregroundStyle(.secondary)
                    Spacer()
                    if pending { Button(L10n.t("Relaunch…")) { relaunch() } }
                }
            }
            Section(L10n.t("Name and logo")) {
                TextField(L10n.t("Church name"), text: Binding(get: { draft.church }, set: { draft.church = String($0.prefix(ChurchBrand.nameLimit)) }),
                          prompt: Text(verbatim: ChurchBrand.standard.upper))
                    .onSubmit(save)
                LabeledContent(L10n.t("Logo")) {
                    HStack {
                        if let logo { ChurchMark(logo: logo, plate: ChurchBrand.needsPlate(logo)) }
                        Button(L10n.t("Choose…")) { chooseLogo() }
                        if logo != nil { Button(L10n.t("Remove")) { removeLogo() } }
                    }
                }
                Text(L10n.t("The name shows in the toolbar and on the phone remote, the logo in the toolbar. A dark logo gets a light plate. The logo that F6 puts on the screens is picked in General."))
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section(L10n.t("Color")) {
                colours(L10n.t("Main color"), L10n.t("The Next button, the picked tab, icons that are on, the Outputs switch and the phone remote."), \.colour, Self.presets)
                colours(L10n.t("Second color"), L10n.t("Behind the picked row and switched-on buttons, and round a picked slide."), \.second, Self.seconds)
            }
            Section(L10n.t("Look")) {
                Picker(L10n.t("Grays"), selection: change(\.ground)) {
                    Text(L10n.t("Neutral")).tag(ChurchBrand.Ground.neutral)
                    Text(L10n.t("Cool")).tag(ChurchBrand.Ground.cool)
                    Text(L10n.t("Warm")).tag(ChurchBrand.Ground.warm)
                }.pickerStyle(.segmented)
                Picker(L10n.t("Corners"), selection: change(\.corners)) {
                    Text(L10n.t("Straight")).tag(ChurchBrand.Corners.straight)
                    Text(L10n.t("Standard")).tag(ChurchBrand.Corners.standard)
                    Text(L10n.t("Round")).tag(ChurchBrand.Corners.round)
                }.pickerStyle(.segmented)
            }
            Section(L10n.t("The same in every church")) {
                Text(L10n.t("Where things are and what they do, red for what is on air, green for what is next, warnings, and the credits. Someone trained in one church can run another."))
                    .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                HStack {
                    Button(L10n.t("Back to Standard")) { reset() }.disabled(draft == .standard && logo == nil)
                    Button(L10n.t("Show in Finder")) { save(); NSWorkspace.shared.activateFileViewerSelecting([ChurchBrand.file(root)]) }.buttonStyle(.link)
                }
                Text(L10n.t("It is kept in the library's Brand folder. Copy that folder to another Mac's library to give it the same look."))
                    .font(.caption).foregroundStyle(.secondary)
            }
            if let problem { Text(problem).font(.caption).foregroundStyle(Signal.warning) }
            if locked { Text(L10n.t("Opened without saving, so the look can't be changed here.")).font(.caption).foregroundStyle(Signal.warning) }
        }
        .formStyle(.grouped)
        .disabled(locked)
        .onDisappear(perform: save)
    }

    /// The second colour goes with the main one until one of its own is picked.
    static let seconds: [(name: String, hex: String?)] = [("As main", nil)] + presets.map { ($0.name, $0.hex ?? ChurchBrand.Palette.standard.accent.hexString) }

    private func colours(_ title: String, _ what: String, _ key: WritableKeyPath<ChurchBrand, String?>, _ list: [(name: String, hex: String?)]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text(title)
                Spacer(minLength: 0)
                // The label stands beside it: a form stretches a picker with its own label across the whole page.
                Text(L10n.t("Your own")).font(.caption).foregroundStyle(.secondary)
                ColorPicker(L10n.t("Your own"), selection: Binding(get: { shown(draft[keyPath: key]).color }, set: { pick(RGBA($0).hexString, key) }), supportsOpacity: false)
                    .labelsHidden()
            }
            Text(what).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 6) { ForEach(list, id: \.name) { p in swatch(p.name, p.hex, key) } }
            if let t = note(key) { Label(t, systemImage: "info.circle").font(.caption).foregroundStyle(refused?.key == key ? Signal.warning : Signal.inkMuted) }
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 2)
    }

    /// A picked colour, or the main one in use when none is picked.
    private func shown(_ hex: String?) -> RGBA { hex.flatMap(RGBA.init(hex:)) ?? draft.palette.accent }

    private func note(_ key: WritableKeyPath<ChurchBrand, String?>) -> String? {
        if let refused, refused.key == key {
            return refused.why == .onAir ? L10n.t("Red is kept for what is on air, so nobody takes one for the other. Pick another color.")
                                         : L10n.t("This green is kept for what is next, so nobody takes one for the other. Pick another color.")
        }
        if key == \.colour, let c = draft.colour, case .lighter = ChurchBrand.verdict(c) { return L10n.t("Shown a little lighter than picked, so words on it stay easy to read.") }
        return nil
    }

    private func swatch(_ name: String, _ hex: String?, _ key: WritableKeyPath<ChurchBrand, String?>) -> some View {
        let on = draft[keyPath: key] == hex
        let c = hex.flatMap(RGBA.init(hex:)) ?? (key == \.colour ? ChurchBrand.Palette.standard.accent : draft.palette.accent)
        return Button { refused = nil; draft[keyPath: key] = hex; save() } label: {
            VStack(spacing: 4) {
                Circle().fill(c.color).frame(width: 24, height: 24).overlay(Circle().stroke(on ? Signal.ink : .clear, lineWidth: 2).padding(-3))
                Text(L10n.t(name)).font(Signal.sans(10, on ? .bold : .regular)).foregroundStyle(on ? Signal.ink : Signal.inkMuted).lineLimit(1).fixedSize()
            }
            .frame(width: 48).contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityLabel(L10n.t(name)).accessibilityAddTraits(on ? .isSelected : [])
    }

    private func pick(_ hex: String, _ key: WritableKeyPath<ChurchBrand, String?>) {
        let v = ChurchBrand.verdict(hex)
        if v == .onAir || v == .next { refused = (key, v); return }       // what was there stays
        refused = nil; draft[keyPath: key] = hex; save()
    }

    private func change<V>(_ key: WritableKeyPath<ChurchBrand, V>) -> Binding<V> {
        Binding(get: { draft[keyPath: key] }, set: { draft[keyPath: key] = $0; save() })
    }

    private func save() {
        guard !locked, draft != ChurchBrand.load(root) else { return }
        do { try draft.save(root); problem = nil } catch { problem = error.localizedDescription }
    }

    private func chooseLogo() {
        let panel = NSOpenPanel(); panel.allowedContentTypes = [.image, .pdf]
        guard panel.runModal() == .OK, let u = panel.url else { return }
        do { try ChurchBrand.setLogo(from: u, root: root); logo = ChurchBrand.logo(root); logoChanged = true; problem = nil } catch { problem = error.localizedDescription }
    }

    private func removeLogo() {
        do { try ChurchBrand.removeLogo(root: root); logo = nil; logoChanged = ChurchBrand.mark != nil; problem = nil } catch { problem = error.localizedDescription }
    }

    private func reset() {
        refused = nil; draft = .standard; save()
        if logo != nil { removeLogo() }
    }

    private func relaunch() {
        save()
        let a = NSAlert()
        a.messageText = L10n.t("Relaunch \(AppIdentity.name)?")
        a.informativeText = L10n.t("The screens may go dark for a moment, so not during a service.")
        a.addButton(withTitle: L10n.t("Relaunch"))
        a.addButton(withTitle: L10n.t("Cancel"))
        guard a.runModal() == .alertFirstButtonReturn else { return }
        Store.shared.saveNow()
        LibraryLock.release()
        ScreensEngineLink.relaunch()
    }
}

/// A piece of the app drawn with a look that isn't in use yet: the toolbar, a picked row and one that isn't, the main button, on air and next.
struct BrandSample: View {
    var brand: ChurchBrand
    var logo: NSImage?
    var body: some View {
        let p = brand.palette
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                ChurchMark(logo: logo, plate: logo.map(ChurchBrand.needsPlate) ?? false)
                AppNameMark(brand: brand)
                Spacer()
                Text(L10n.t("Button##sample")).font(Signal.sans(12, .semibold)).foregroundStyle(p.onAction.color)
                .padding(.horizontal, 14).frame(height: 28)
                .background(RoundedRectangle(cornerRadius: p.rSM).fill(p.accent.color))
            }
            .padding(.horizontal, 12).frame(height: 48).background(p.chrome.color)
            HStack(alignment: .top, spacing: 12) {
                VStack(spacing: 2) {
                    row(L10n.t("Picked##sample"), on: true, p)
                    row(L10n.t("Not picked##sample"), on: false, p)
                }
                .padding(6).frame(width: 170).background(p.surface.color)
                tile(L10n.t("Picked##sample"), p.accentStrong.color, p)
                tile(L10n.t("On air"), Signal.program, p)
                tile(L10n.t("Next##slide"), Signal.preview, p)
                Spacer(minLength: 0)
            }
            .padding(12).frame(maxWidth: .infinity, alignment: .leading).background(p.bg.color)
        }
        .clipShape(RoundedRectangle(cornerRadius: p.rLG))
        .overlay(RoundedRectangle(cornerRadius: p.rLG).stroke(p.line.color))
        .environment(\.colorScheme, .dark)
        .accessibilityElement(children: .ignore).accessibilityLabel(L10n.t("Sample"))
    }

    private func row(_ t: String, on: Bool, _ p: ChurchBrand.Palette) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "music.note").font(.system(size: 11)).foregroundStyle(on ? p.accent.color : Signal.inkMuted)
            Text(t).font(Signal.sans(12, on ? .semibold : .regular)).foregroundStyle(on ? Signal.ink : Signal.inkMuted).lineLimit(1)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 8).frame(height: 26).background(RoundedRectangle(cornerRadius: p.rSM).fill(on ? p.accentSoft.color : .clear))
    }

    private func tile(_ t: String, _ c: Color, _ p: ChurchBrand.Palette) -> some View {
        Text(t).font(Signal.sans(11, .bold)).foregroundStyle(c).lineLimit(1).frame(width: 96, height: 58)
            .background(RoundedRectangle(cornerRadius: p.rSM).fill(Signal.surfaceSunken))
            .overlay(RoundedRectangle(cornerRadius: p.rSM).stroke(c, lineWidth: 2))
    }
}
