import SwiftUI

// Our addition (not in Churchfront Screens): a box that blurs the picture or video behind it, like frosted glass. Windows lay a
// blurred copy of the media layer over it, cut to the boxes; the video outputs do the same with Core Image (FrameCompositor).
// What is blurred is the background, not the other objects under the box.

extension Slide {
    /// The blurs its objects ask for, each once.
    var backdropBlurs: [Double] { Array(Set(elements.map(\.backdropBlur).filter { $0 > 0.5 })).sorted() }
}

/// The boxes of one blur, white on nothing, as they sit on the slide.
struct BackdropShapes: View {
    var slide: Slide
    var theme: Theme
    var radius: Double

    var body: some View {
        FitDesign(design: slide.designSize) {
            ZStack(alignment: .topLeading) {
                Color.clear
                ForEach(slide.elements.filter { $0.backdropBlur == radius }) { e in
                    let box = (e.kind == .text && e.box == .safe) ? theme.textBox : e.box
                    OutlineShape(element: e).fill(.white)
                        .frame(width: box.w, height: box.h)
                        .scaleEffect(x: e.flipX ? -1 : 1, y: e.flipY ? -1 : 1)
                        .modifier(Feather(amount: e.feather))
                        .opacity(e.opacity)
                        .rotationEffect(.degrees(e.rotation))
                        .modifier(ArrivalEffect(arrival: e.arrival, size: CGSize(width: box.w, height: box.h)))
                        .position(x: box.x + box.w / 2, y: box.y + box.h / 2)
                }
            }
            .frame(width: slide.designSize.width, height: slide.designSize.height, alignment: .topLeading)
        }
    }
}

/// `picture` blurred and cut to the slide's glass boxes, for a background drawn with the slide itself.
struct BackdropPanes<Picture: View>: View {
    var slide: Slide
    var theme: Theme
    @ViewBuilder var picture: () -> Picture

    var body: some View {
        ForEach(slide.backdropBlurs, id: \.self) { r in
            picture().blur(radius: r, opaque: true).mask { BackdropShapes(slide: slide, theme: theme, radius: r) }
        }
    }
}

/// A blur that isn't there at all when it is nothing: the plain media layer stays the video's own layer.
struct OptionalBlur: ViewModifier {
    var radius: Double
    func body(content: Content) -> some View { if radius > 0 { content.blur(radius: radius, opaque: true) } else { content } }
}
