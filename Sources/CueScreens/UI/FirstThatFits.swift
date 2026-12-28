// Our addition (not in Churchfront Screens): a bar that shrinks by steps with its window.
import SwiftUI

/// The fullest of `steps` rows that fits the width there is. Each row's width is measured once, on a hidden copy, and again only when the
/// copy itself changes: `ViewThatFits` measured every row at every change in the bar, and with our whole library the operator's window stood
/// still a third of a second at each slide, clear and picture. The copy (`probe`) must be as wide as the row and read nothing that changes
/// while a service runs.
struct FirstThatFits<Row: View, Probe: View>: View {
    var steps: Int
    @ViewBuilder var row: (Int) -> Row
    @ViewBuilder var probe: (Int) -> Probe
    @State private var needs: [Int: CGFloat] = [:]
    @State private var width: CGFloat = 0

    /// The first step whose width fits, the last when none does; the last too until everything is measured.
    static func step(_ needs: [Int: CGFloat], steps: Int, width: CGFloat) -> Int {
        guard width > 0, needs.count >= steps else { return steps - 1 }
        return (0..<steps).first { (needs[$0] ?? .infinity) <= width + 0.5 } ?? steps - 1
    }

    var body: some View {
        row(Self.step(needs, steps: steps, width: width))
            .frame(minWidth: 0, maxWidth: .infinity)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            .background {
                ZStack {
                    ForEach(0..<steps, id: \.self) { i in
                        probe(i).fixedSize().onGeometryChange(for: CGFloat.self) { $0.size.width } action: { needs[i] = $0 }
                    }
                }
                .frame(width: 0, height: 0).hidden().allowsHitTesting(false).accessibilityHidden(true)
            }
    }
}
