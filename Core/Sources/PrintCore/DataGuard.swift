import Foundation

// The pure rules behind "nothing is ever lost and a removal never comes back". No disk here: the Store calls
// these and they are tested. Removed records keep their tombstone for good: an old device can never bring one back.

public extension ShopData {
    /// How many of every kind, for proving a copy or a file.
    struct Counts: Equatable, Sendable {
        public var spools = 0, things = 0, prints = 0, unreadable = 0
    }
    var counts: Counts {
        Counts(spools: spools.count, things: things.count, prints: prints.count,
               unreadable: unreadableSpools.count + unreadableThings.count + unreadablePrints.count)
    }
    /// No record of any kind (removed ones count: they are what carries a removal to the other devices).
    /// A file that holds nothing is never written: it could only ever replace something.
    var holdsNothing: Bool { counts == Counts() }
    var isEmpty: Bool { holdsNothing }
}

public enum DataGuard {
    public struct Restored: Equatable {
        public var data: ShopData
        /// Records that exist now but not in the copy: they are removed (with a tombstone), visibly.
        public var removed: Int
        public var broughtBack: Int
    }

    /// Everything as it was in a safety copy, in a form that HOLDS on every device: each restored record is stamped
    /// "now", so it wins over the newer (unwanted) versions the other devices still have; what exists now but not in
    /// the copy is removed with a tombstone, never silently.
    public static func restored(copy: ShopData, current: ShopData, now: Date = .stamp) -> Restored {
        var out = copy
        var removed = 0, back = 0
        func go<T: Record>(_ path: WritableKeyPath<ShopData, [T]>) {
            var list = copy[keyPath: path]
            let inCopy = Set(list.map(\.id))
            for i in list.indices { list[i].meta.modifiedAt = now; if !list[i].isRemoved { back += 1 } }
            for var r in current[keyPath: path] where !inCopy.contains(r.id) {
                if !r.isRemoved { removed += 1; r.meta.deletedAt = now }
                r.meta.modifiedAt = now
                list.append(r)
            }
            out[keyPath: path] = list
        }
        go(\.spools); go(\.things); go(\.prints)
        let both = ShopData.merged(current, copy)
        out.unreadableSpools = both.unreadableSpools; out.unreadableThings = both.unreadableThings; out.unreadablePrints = both.unreadablePrints
        out.format = max(copy.format, current.format)
        return Restored(data: out, removed: removed, broughtBack: back)
    }

    /// The proof before a file is written: the bytes decode again and hold the same number of every kind of record
    /// as what is in memory. Nothing that fails this is written.
    public static func bytesHold(_ bytes: Data, _ data: ShopData) -> Bool {
        guard let back = try? JSONDecoder.app.decode(ShopData.self, from: bytes) else { return false }
        return back.counts == data.counts
    }
}
