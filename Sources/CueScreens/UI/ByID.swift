import SwiftUI

extension Binding where Value: MutableCollection, Value.Element: Identifiable {
    /// One item of a list, found by its id each time it is read or changed. `$list[i]` and `ForEach($list)` hold on to
    /// the item's place instead: when a click, a drop or the end of typing reaches a control before it is redrawn, and
    /// the list got shorter meanwhile, that place is gone and the app quits, or it is another item's.
    /// An item that is no longer in the list reads as it was, and changes to it go nowhere.
    /// After Joel Fernandez's copy (JoelFernandez0306, 071236f).
    func byID(_ item: Value.Element) -> Binding<Value.Element> {
        Binding<Value.Element>(
            get: { wrappedValue.first { $0.id == item.id } ?? item },
            set: { v in if let i = wrappedValue.firstIndex(where: { $0.id == item.id }) { wrappedValue[i] = v } })
    }
}

/// `ForEach($list)` with every item found by its id (see `byID`).
struct ForEachByID<List: MutableCollection & RandomAccessCollection, Row: View>: View where List.Element: Identifiable {
    @Binding var list: List
    var row: (Binding<List.Element>) -> Row
    init(_ list: Binding<List>, @ViewBuilder row: @escaping (Binding<List.Element>) -> Row) { _list = list; self.row = row }
    var body: some View { ForEach(list) { item in row($list.byID(item)) } }
}
