import AppKit
import CoreImage
import CoreImage.CIFilterBuiltins

// Our addition (not in Churchfront Screens): a list of picture effects on any picture or video, done in the one place every
// screen, output and recording takes its picture from (`MediaFilter`). They run in the order of the list.

struct MediaEffect: Codable, Hashable, Identifiable {
    enum Kind: String, Codable, CaseIterable, Identifiable {
        case exposure, warmth, hue, vibrance, tint, sepia, blackWhite, invert, posterize
        case vignette, softEdges, glow, sharpen, motionBlur, zoomBlur
        case pixels, crystals, dots, comic, edges, kaleidoscope
        var id: String { rawValue }
        var title: String {
            switch self {
            case .exposure: "Exposure"; case .warmth: "Warmth"; case .hue: "Hue"; case .vibrance: "Vibrance"; case .tint: "One color"
            case .sepia: "Sepia"; case .blackWhite: "Black and white"; case .invert: "Negative"; case .posterize: "Few colors"
            case .vignette: "Dark edges"; case .softEdges: "Blurred edges"; case .glow: "Glow"; case .sharpen: "Sharpen"
            case .motionBlur: "Motion blur"; case .zoomBlur: "Zoom blur"
            case .pixels: "Pixels"; case .crystals: "Crystals"; case .dots: "Printed dots"; case .comic: "Comic"; case .edges: "Outlines only"
            case .kaleidoscope: "Kaleidoscope"
            }
        }
        /// Goes both ways from nothing in the middle.
        var signed: Bool { [.exposure, .warmth, .hue, .vibrance].contains(self) }
        var range: ClosedRange<Double> { signed ? -1...1 : 0...1 }
        var start: Double { signed ? 0.25 : 0.5 }
        static let groups: [(String, [Kind])] = [("Color", [.exposure, .warmth, .hue, .vibrance, .tint, .sepia, .blackWhite, .invert, .posterize]),
                                                 ("Light and blur", [.vignette, .softEdges, .glow, .sharpen, .motionBlur, .zoomBlur]),
                                                 ("Pattern", [.pixels, .crystals, .dots, .comic, .edges, .kaleidoscope])]
    }
    var id = UUID()
    var kind: Kind
    var amount: Double
    var color: RGBA? = nil                // One color

    init(_ kind: Kind, _ amount: Double? = nil, color: RGBA? = nil) { self.kind = kind; self.amount = amount ?? kind.start; self.color = color }

    /// `scale` is pixels per point of the 1080 high design, so an effect looks the same on every screen.
    func apply(_ img: CIImage, scale k: CGFloat) -> CIImage {
        let r = img.extent
        guard abs(amount) > 0.001, !r.isInfinite, r.width > 1, r.height > 1 else { return img }
        let a = Float(amount), whole = img.clampedToExtent(), mid = CGPoint(x: r.midX, y: r.midY)
        var out: CIImage?
        switch kind {
        case .exposure: let f = CIFilter.exposureAdjust(); f.inputImage = img; f.ev = a * 2; out = f.outputImage
        case .warmth:
            let f = CIFilter.temperatureAndTint(); f.inputImage = img
            f.neutral = CIVector(x: 6500, y: 0); f.targetNeutral = CIVector(x: 6500 - CGFloat(a) * (a > 0 ? 3000 : 6000), y: 0); out = f.outputImage
        case .hue: let f = CIFilter.hueAdjust(); f.inputImage = img; f.angle = a * .pi; out = f.outputImage
        case .vibrance: let f = CIFilter.vibrance(); f.inputImage = img; f.amount = a; out = f.outputImage
        case .tint:
            let f = CIFilter.colorMonochrome(); f.inputImage = img; f.intensity = a
            let c = color ?? RGBA(r: 0.25, g: 0.5, b: 1); f.color = CIColor(red: c.r, green: c.g, blue: c.b); out = f.outputImage
        case .sepia: let f = CIFilter.sepiaTone(); f.inputImage = img; f.intensity = a; out = f.outputImage
        case .blackWhite: let f = CIFilter.colorControls(); f.inputImage = img; f.saturation = 1 - a; f.contrast = 1 + a * 0.08; f.brightness = 0; out = f.outputImage
        case .invert: let f = CIFilter.colorInvert(); f.inputImage = img; out = mix(img, f.outputImage)
        case .posterize: let f = CIFilter.colorPosterize(); f.inputImage = img; f.levels = max(2, 24 - 22 * a); out = f.outputImage
        case .vignette:
            let f = CIFilter.vignetteEffect(); f.inputImage = img; f.center = mid; f.intensity = a
            f.radius = Float(hypot(r.width, r.height) / 2) * 0.75; f.falloff = 0.55; out = f.outputImage
        case .softEdges:
            // Sharp in the middle, blurred towards the edges.
            let b = CIFilter.gaussianBlur(); b.inputImage = whole; b.radius = a * 40 * Float(k)
            let m = min(r.width, r.height) * 0.16, inner = CIImage(color: .white).cropped(to: r.insetBy(dx: m, dy: m)).composited(over: CIImage(color: .black).cropped(to: r))
            let s = CIFilter.gaussianBlur(); s.inputImage = inner.clampedToExtent(); s.radius = Float(m / 2)
            let f = CIFilter.blendWithMask(); f.inputImage = img; f.backgroundImage = b.outputImage?.cropped(to: r); f.maskImage = s.outputImage?.cropped(to: r); out = f.outputImage
        case .glow: let f = CIFilter.bloom(); f.inputImage = whole; f.radius = 26 * Float(k); f.intensity = a * 1.4; out = f.outputImage
        case .sharpen: let f = CIFilter.sharpenLuminance(); f.inputImage = whole; f.sharpness = a * 2; f.radius = max(1, 2 * Float(k)); out = f.outputImage
        case .motionBlur: let f = CIFilter.motionBlur(); f.inputImage = whole; f.radius = a * 60 * Float(k); f.angle = 0; out = f.outputImage
        case .zoomBlur: let f = CIFilter.zoomBlur(); f.inputImage = whole; f.center = mid; f.amount = a * 60 * Float(k); out = f.outputImage
        case .pixels: let f = CIFilter.pixellate(); f.inputImage = whole; f.center = mid; f.scale = max(1, a * 90 * Float(k)); out = f.outputImage
        case .crystals: let f = CIFilter.crystallize(); f.inputImage = whole; f.center = mid; f.radius = max(1, a * 70 * Float(k)); out = f.outputImage
        case .dots: let f = CIFilter.dotScreen(); f.inputImage = img; f.center = mid; f.angle = 0.6; f.width = max(2, (4 + a * 22) * Float(k)); f.sharpness = 0.7; out = f.outputImage
        case .comic: let f = CIFilter.comicEffect(); f.inputImage = whole; out = mix(img, f.outputImage)
        case .edges: let f = CIFilter.edges(); f.inputImage = whole; f.intensity = 1 + a * 9; out = f.outputImage
        case .kaleidoscope: let f = CIFilter.kaleidoscope(); f.inputImage = whole; f.count = Int(3 + (a * 9).rounded()); f.center = mid; f.angle = 0; out = f.outputImage
        }
        return (out ?? img).cropped(to: r)
    }

    /// Part of the way from the picture to the changed one, for effects that are only on or off.
    private func mix(_ from: CIImage, _ to: CIImage?) -> CIImage? {
        guard let to, amount < 0.999 else { return to }
        let f = CIFilter.dissolveTransition(); f.inputImage = from; f.targetImage = to.cropped(to: from.extent); f.time = Float(amount); return f.outputImage
    }

    /// ProPresenter's name for an effect, from a picture's settings there: the closest of ours.
    static func named(_ name: String, _ amount: Double?) -> MediaEffect? {
        let n = name.lowercased()
        let kind: Kind? = n.contains("sepia") ? .sepia : n.contains("invert") ? .invert : n.contains("hue") ? .hue : n.contains("exposure") ? .exposure
            : n.contains("vignette") ? .vignette : n.contains("edge blur") ? .softEdges : n.contains("glow") || n.contains("bloom") ? .glow
            : n.contains("pixel") || n.contains("mosaic") ? .pixels : n.contains("crystal") ? .crystals : n.contains("halftone") || n.contains("dot") ? .dots
            : n.contains("poster") ? .posterize : n.contains("comic") || n.contains("toon") ? .comic : n.contains("edge") ? .edges
            : n.contains("motion") ? .motionBlur : n.contains("zoom") ? .zoomBlur : n.contains("sharp") ? .sharpen : n.contains("kaleido") ? .kaleidoscope
            : n.contains("mono") || n.contains("black") ? .blackWhite : n.contains("tint") || n.contains("color filter") ? .tint : nil
        return kind.map { k in MediaEffect(k, amount.map { min(1, max(k.range.lowerBound, $0)) }) }
    }
}
