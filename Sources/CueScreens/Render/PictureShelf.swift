// Our addition (not in Churchfront Screens): pictures kept in memory up to a size. The app kept every picture it had shown, at full size,
// until it quit; a wall's picture is 30 MB, so a long service with many of them filled the Mac.
import AppKit

/// The pictures asked for lately, up to `limit` bytes; past that, the ones not asked for the longest go. One still on a screen or in a
/// thumbnail is found again without reading its file, however long ago it was asked for.
final class PictureShelf<Key: Hashable>: @unchecked Sendable {
    private struct Kept { let image: NSImage; let bytes: Int; var used: Int }
    private struct Seen { weak var image: NSImage? }
    private let lock = NSLock()
    private var kept: [Key: Kept] = [:]
    private var seen: [Key: Seen] = [:]
    private var tick = 0
    private var total = 0
    let limit: Int

    init(megabytes: Int) {
        #if DEBUG
        limit = (ProcessInfo.processInfo.environment["CUESCREENS_SHELFMB"].flatMap(Int.init) ?? megabytes) << 20     // to compare with and without
        #else
        limit = megabytes << 20
        #endif
    }

    subscript(key: Key) -> NSImage? {
        lock.lock(); defer { lock.unlock() }
        tick += 1
        if let k = kept[key] { kept[key]!.used = tick; return k.image }
        guard let i = seen[key]?.image else { return nil }
        put(i, key)
        return i
    }

    func keep(_ image: NSImage, as key: Key) {
        lock.lock(); defer { lock.unlock() }
        tick += 1
        put(image, key)
    }

    private func put(_ image: NSImage, _ key: Key) {
        if let old = kept.removeValue(forKey: key) { total -= old.bytes }
        let b = Self.bytes(image)
        kept[key] = Kept(image: image, bytes: b, used: tick); total += b
        seen[key] = Seen(image: image)
        // The newest always stays, even one bigger than the shelf.
        while total > limit, kept.count > 1, let old = kept.min(by: { $0.value.used < $1.value.used }) { kept[old.key] = nil; total -= old.value.bytes }
        if seen.count > 2 * kept.count + 200 { seen = seen.filter { $0.value.image != nil } }
    }

    /// What is held now, for the self test.
    var held: (count: Int, bytes: Int) { lock.lock(); defer { lock.unlock() }; return (kept.count, total) }

    /// A picture's size once drawn: four bytes a pixel.
    static func bytes(_ i: NSImage) -> Int {
        let px = i.representations.map { $0.pixelsWide * $0.pixelsHigh }.max() ?? 0
        return max(px > 0 ? px : Int(i.size.width * i.size.height), 1) * 4
    }
}
