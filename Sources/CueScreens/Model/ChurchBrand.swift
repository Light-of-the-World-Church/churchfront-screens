// Our addition (not in Churchfront Screens): the layer each church makes its own.
import AppKit

/// A church's own name, mark, colour and look, over an app that is otherwise the same for everyone.
///
/// It lives in the library, in a folder of its own (`Brand/brand.json`, `Brand/logo.png`), so it goes where the library goes and an update
/// of the app never touches it. It is read once, at launch: nothing on screen changes colour while a service runs.
///
/// What a church can't change, so that anyone trained on one can run another: where things are, what they are called and what they do, the
/// red of what is on air, the green of what is next, warnings, the app's own name on the Mac, and the credits. A file that is damaged, or
/// asks for more than this, gives the standard look for that part.
struct ChurchBrand: Codable, Equatable {
    /// The tint of the greys. Slight, so pictures still read true beside them.
    enum Ground: String, Codable, CaseIterable { case neutral, cool, warm }
    enum Corners: String, Codable, CaseIterable { case straight, standard, round }

    /// The church's name, over the app's own in the toolbar and on the phone remote. Empty: the app's name alone.
    var church = ""
    /// "#RRGGBB", as picked. Nil: the standard blue. What is shown is `verdict` of it.
    var colour: String?
    /// The second colour, as picked: behind what is picked and round a picked slide. Nil: it goes with the main one.
    var second: String?
    var ground = Ground.neutral
    var corners = Corners.standard

    static let standard = ChurchBrand()
    static let nameLimit = 18

    init() {}
    enum CodingKeys: String, CodingKey { case church, colour, second, ground, corners }
    /// Each part apart: one that can't be read is the standard one, and the rest still count.
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        church = Self.cleaned((try? c.decode(String.self, forKey: .church)) ?? "")
        colour = (try? c.decode(String.self, forKey: .colour)).flatMap { RGBA(hex: $0)?.hexString }
        second = (try? c.decode(String.self, forKey: .second)).flatMap { RGBA(hex: $0)?.hexString }
        ground = (try? c.decode(Ground.self, forKey: .ground)) ?? .neutral
        corners = (try? c.decode(Corners.self, forKey: .corners)) ?? .standard
    }

    /// One line, no longer than fits over the app's name.
    static func cleaned(_ s: String) -> String {
        let one = s.components(separatedBy: .controlCharacters).joined(separator: " ").components(separatedBy: .whitespacesAndNewlines).filter { !$0.isEmpty }.joined(separator: " ")
        return String(one.prefix(nameLimit)).trimmingCharacters(in: .whitespaces)
    }

    // MARK: The name

    /// The app's own name in two: what stands small above, and the part that always stays.
    private static let own = AppIdentity.name.components(separatedBy: " - ")
    var upper: String { church.isEmpty ? (Self.own.count == 2 ? Self.own[0] : "") : church }
    var lower: String { Self.own.last ?? AppIdentity.name }
    var name: String { church.isEmpty ? AppIdentity.name : "\(church) - \(lower)" }
    /// For the phone remote's page.
    var htmlName: String {
        name.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;").replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;").replacingOccurrences(of: "'", with: "&#39;").replacingOccurrences(of: "[[", with: "[")
    }

    // MARK: The colour

    enum Verdict: Equatable { case fine(RGBA), lighter(RGBA), onAir, next }
    /// On air and next up, as in Signal. These two are the same in every church.
    static let tallies: (onAir: RGBA, next: RGBA) = (RGBA(hex: "#EF4136")!, RGBA(hex: "#4FD8C4")!)

    /// What a picked colour becomes: itself when it can be read everywhere it is used, a lighter one of the same kind when it can't, and
    /// nothing at all when it could be taken for on air or next up.
    static func verdict(_ hex: String) -> Verdict {
        guard let picked = RGBA(hex: hex) else { return .fine(Palette.standard.accent) }
        let (h, s, _) = picked.hsb
        if s >= 0.25, picked.hsb.b > 0.12 {
            if turn(h, tallies.onAir.hsb.h) < 22.0 / 360 { return .onAir }
            if turn(h, tallies.next.hsb.h) < 14.0 / 360 { return .next }
        }
        var c = picked, step = 0
        while step < 50, !reads(c) { step += 1; c = picked.mixed(with: .white, Double(step) / 50) }
        return step == 0 ? .fine(c) : .lighter(c)
    }

    /// How far apart two hues are, round the wheel.
    private static func turn(_ a: Double, _ b: Double) -> Double { let d = abs(a - b); return min(d, 1 - d) }

    /// Dark words on it, it on a menu and on a picked row: all easy to read. A grey one has to be near white, or a picked tab looks like the others.
    static func reads(_ c: RGBA) -> Bool {
        let soft = Palette.soft(c)
        return c.contrast(Palette.standard.onAction) >= 7 && c.contrast(Palette.standard.surfaceRaised) >= 5 && c.contrast(soft) >= 4.5
            && (c.hsb.s >= 0.15 || c.luminance >= 0.7)
    }

    /// The colours the app is drawn with. Only these move with a church; the rest of Signal is fixed.
    struct Palette: Equatable {
        var bg = RGBA(hex: "#121212")!, surface = RGBA(hex: "#1C1C1C")!, surfaceHeader = RGBA(hex: "#262626")!, chrome = RGBA(hex: "#232323")!
        var surfaceRaised = RGBA(hex: "#2E2E2E")!, line = RGBA(hex: "#333333")!
        var accent = RGBA(hex: "#CAE7F9")!, accentStrong = RGBA(hex: "#7CC2EE")!, accentSoft = RGBA(hex: "#2B3A45")!, actionHover = RGBA(hex: "#A6D6F4")!
        let onAction = RGBA(hex: "#121212")!
        var rXS = 2.0, rSM = 4.0, rMD = 6.0, rLG = 10.0
        static let standard = Palette()

        /// A picked row's fill: the same hue, dark enough for light words.
        static func soft(_ c: RGBA) -> RGBA { let (h, s, _) = c.hsb; return RGBA(h: h, s: s < 0.1 ? 0.04 : 0.38, b: 0.27) }
    }

    var palette: Palette {
        var p = Palette.standard
        if let colour {
            switch Self.verdict(colour) {
            case .fine(let c), .lighter(let c):
                p.accent = c; p.accentSoft = Palette.soft(c)
                p.actionHover = c.mixed(with: .black, 0.08); p.accentStrong = c.mixed(with: .black, 0.16)
            case .onAir, .next: break       // the standard blue
            }
        }
        if let second {
            switch Self.verdict(second) {
            case .fine(let c), .lighter(let c):
                p.accentStrong = c.mixed(with: .black, 0.16)
                // Dark enough for the main colour to be read on it, whichever two are picked.
                p.accentSoft = Palette.soft(c); var n = 0
                while n < 12, p.accent.contrast(p.accentSoft) < 4.5 { n += 1; p.accentSoft = p.accentSoft.mixed(with: .black, 0.06) }
            case .onAir, .next: break       // it goes with the main one
            }
        }
        if ground != .neutral {
            let (r, b) = ground == .cool ? (0.93, 1.16) : (1.09, 0.90)
            func tint(_ c: RGBA) -> RGBA { RGBA(r: min(1, c.r * r), g: c.g, b: min(1, c.b * b)) }
            p.bg = tint(p.bg); p.surface = tint(p.surface); p.surfaceHeader = tint(p.surfaceHeader); p.chrome = tint(p.chrome)
            p.surfaceRaised = tint(p.surfaceRaised); p.line = tint(p.line)
        }
        if corners != .standard {
            let k = corners == .straight ? 0.0 : 1.8
            p.rXS *= k; p.rSM *= k; p.rMD *= k; p.rLG *= k
        }
        return p
    }

    // MARK: On disk

    static func folder(_ root: URL) -> URL { root.appendingPathComponent("Brand") }
    static func file(_ root: URL) -> URL { folder(root).appendingPathComponent("brand.json") }
    static func logoFile(_ root: URL) -> URL { folder(root).appendingPathComponent("logo.png") }

    static func load(_ root: URL) -> ChurchBrand {
        guard let d = try? Data(contentsOf: file(root)), d.count < 100_000, let b = try? JSONDecoder().decode(ChurchBrand.self, from: d) else { return .standard }
        return b
    }

    func save(_ root: URL) throws {
        var b = self; b.church = Self.cleaned(church)
        try FileManager.default.createDirectory(at: Self.folder(root), withIntermediateDirectories: true)
        let e = JSONEncoder(); e.outputFormatting = [.prettyPrinted, .sortedKeys]
        try e.encode(b).write(to: Self.file(root), options: .atomic)
    }

    // MARK: The mark

    /// Longest side of the kept copy: sharp at any size the app draws it, and never a 40-megapixel photograph in the toolbar.
    static let logoSide = 512

    struct Problem: LocalizedError { var errorDescription: String? }

    /// Keeps a copy of a picture as this church's mark. The picture itself is left where it is.
    static func setLogo(from url: URL, root: URL) throws {
        guard let img = NSImage(contentsOf: url), let png = small(img) else { throw Problem(errorDescription: L10n.t("\(url.lastPathComponent) isn't a picture this app can read.")) }
        try FileManager.default.createDirectory(at: folder(root), withIntermediateDirectories: true)
        try png.write(to: logoFile(root), options: .atomic)
    }

    static func removeLogo(root: URL) throws {
        let f = logoFile(root)
        if FileManager.default.fileExists(atPath: f.path) { try FileManager.default.trashItem(at: f, resultingItemURL: nil) }
    }

    static func logo(_ root: URL) -> NSImage? {
        guard let d = try? Data(contentsOf: logoFile(root)), let i = NSImage(data: d), i.isValid, i.size.width > 0, i.size.height > 0 else { return nil }
        return i
    }

    private static func small(_ img: NSImage) -> Data? {
        // A drawing (PDF, SVG) has no pixels of its own and is made as sharp as is kept; a picture is never enlarged.
        let rep = img.representations.max { $0.pixelsWide < $1.pixelsWide }
        let own = rep.map { CGSize(width: $0.pixelsWide, height: $0.pixelsHigh) } ?? .zero
        let from = own.width > 0 && own.height > 0 ? own : img.size
        guard from.width > 0, from.height > 0 else { return nil }
        let k = CGFloat(logoSide) / max(from.width, from.height), f = own.width > 0 ? min(1, k) : k
        let w = max(1, Int((from.width * f).rounded())), h = max(1, Int((from.height * f).rounded()))
        guard let r = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: h, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                       colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0), let g = NSGraphicsContext(bitmapImageRep: r) else { return nil }
        NSGraphicsContext.saveGraphicsState(); defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = g; g.imageInterpolation = .high
        img.draw(in: CGRect(x: 0, y: 0, width: w, height: h), from: .zero, operation: .copy, fraction: 1)
        g.flushGraphics()
        return r.representation(using: .png, properties: [:])
    }

    /// A dark mark would be lost on the dark toolbar, so it stands on a light plate.
    static func needsPlate(_ img: NSImage) -> Bool {
        guard let t = img.tiffRepresentation, let r = NSBitmapImageRep(data: t) else { return false }
        var sum = 0.0, n = 0.0
        for y in stride(from: 0, to: r.pixelsHigh, by: max(1, r.pixelsHigh / 40)) {
            for x in stride(from: 0, to: r.pixelsWide, by: max(1, r.pixelsWide / 40)) {
                guard let c = r.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) else { continue }
                let a = Double(c.alphaComponent)
                sum += a * RGBA(r: Double(c.redComponent), g: Double(c.greenComponent), b: Double(c.blueComponent)).luminance; n += a
            }
        }
        return n > 0 && (sum / n + 0.05) / (Palette.standard.chrome.luminance + 0.05) < 3
    }

    // MARK: In use

    /// This launch's library folder, found without asking anything: colours are wanted before the library is open.
    static let root: URL = {
        if let env = ProcessInfo.processInfo.environment["CUESCREENS_LIBRARY"] { return URL(fileURLWithPath: env) }
        return LibraryLocation.chosen.map { URL(fileURLWithPath: $0) } ?? LibraryLocation.defaultRoot
    }()
    /// What this launch is drawn with.
    static let shown = load(root)
    static let colours = shown.palette
    nonisolated(unsafe) static let mark: NSImage? = logo(root)
    static let markOnPlate = mark.map(needsPlate) ?? false
}

extension RGBA {
    /// How bright it is to the eye, 0 to 1 (WCAG).
    var luminance: Double {
        func lin(_ v: Double) -> Double { v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
        return 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b)
    }
    func contrast(_ o: RGBA) -> Double { let a = luminance, b = o.luminance; return (max(a, b) + 0.05) / (min(a, b) + 0.05) }
    func mixed(with o: RGBA, _ t: Double) -> RGBA { RGBA(r: r + (o.r - r) * t, g: g + (o.g - g) * t, b: b + (o.b - b) * t) }

    /// Hue, saturation, brightness, each 0 to 1.
    var hsb: (h: Double, s: Double, b: Double) {
        let hi = max(r, g, b), lo = min(r, g, b), d = hi - lo
        guard d > 0.0001 else { return (0, 0, hi) }
        let h = hi == r ? (g - b) / d + (g < b ? 6 : 0) : hi == g ? (b - r) / d + 2 : (r - g) / d + 4
        return (h / 6, d / hi, hi)
    }
    init(h: Double, s: Double, b: Double) {
        func f(_ n: Double) -> Double { let k = (n + h * 6).truncatingRemainder(dividingBy: 6); return b - b * s * max(0, min(k, 4 - k, 1)) }
        self.init(r: f(5), g: f(3), b: f(1))
    }
}
