import Foundation

// Everything AMS Print Shop stores. One file in iCloud (`shop.json`), merged record by record; photos lie beside
// it as files of their own (`Photos/<name>.jpg`), written once and never changed.
// 🚨 A new stored field anywhere in here: raise `ShopData.currentFormat` by one in the same version.
// 🚨 Nothing real ever lives in this repository: every example, test and picture uses invented values.

/// What every record carries.
public struct Meta: Codable, Equatable, Sendable {
    public var createdAt: Date
    public var modifiedAt: Date
    /// Removed records stay as a tombstone so the removal reaches the other devices.
    public var deletedAt: Date?
    public init(now: Date = .stamp) { createdAt = now; modifiedAt = now; deletedAt = nil }
    enum CodingKeys: String, CodingKey { case createdAt, modifiedAt, deletedAt }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        createdAt = try c.get(.createdAt, Date(timeIntervalSince1970: 0))
        modifiedAt = try c.get(.modifiedAt, createdAt)
        deletedAt = try c.opt(.deletedAt)
    }
    public mutating func touch(_ now: Date = .stamp) { modifiedAt = now }
}

// MARK: - A spool

/// How full a spool is. Rough on purpose (his pick): four steps, tapped by hand. Never grams.
public enum Level: String, CaseIterable, Identifiable, Sendable {
    case full, half, low, empty
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .full: "Full"
        case .half: "Half"
        case .low: "Low"
        case .empty: "Empty"
        }
    }
    /// How many of the four small bars are filled.
    public var bars: Int {
        switch self {
        case .full: 4
        case .half: 2
        case .low: 1
        case .empty: 0
        }
    }
    /// From a "percent left" figure another program kept: 75 and up is Full, 35 and up Half, above 0 Low.
    public static func from(percent: Int) -> Level {
        percent >= 75 ? .full : percent >= 35 ? .half : percent > 0 ? .low : .empty
    }
}

/// Where a spool is: one of the four places of the printer's spool box, or on the shelf.
public enum SpoolPlace: String, CaseIterable, Identifiable, Sendable {
    case box1, box2, box3, box4, shelf
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .box1: "Box 1"
        case .box2: "Box 2"
        case .box3: "Box 3"
        case .box4: "Box 4"
        case .shelf: "Shelf"
        }
    }
    public var inBox: Bool { self != .shelf }
}

/// The materials offered when a spool is added; any other word can be typed.
public enum Material {
    public static let common = ["PLA", "PETG", "TPU", "ABS", "ASA", "PC", "PA"]
}

public struct Spool: Record, Sendable {
    public static let kindName = "Spool"
    public var id: String
    public var meta: Meta
    /// "PLA", "PETG" …
    public var material: String
    /// The maker's line, when known: "PLA Basic", "PLA Matte".
    public var line: String
    /// "Yellow".
    public var colourName: String
    /// "F4EE2A" (no #).
    public var colourHex: String
    public var level: String
    public var brand: String
    public var shop: String
    public var place: String
    public var note: String

    public init(id: String = newID("spool"), material: String = "PLA", line: String = "", colourName: String = "", colourHex: String = "9A9A9A",
                level: Level = .full, brand: String = "", shop: String = "", place: SpoolPlace = .shelf, note: String = "", now: Date = .stamp) {
        self.id = id; meta = Meta(now: now); self.material = material; self.line = line; self.colourName = colourName
        self.colourHex = colourHex; self.level = level.rawValue; self.brand = brand; self.shop = shop; self.place = place.rawValue; self.note = note
    }
    enum CodingKeys: String, CodingKey { case id, meta, material, line, colourName, colourHex, level, brand, shop, place, note }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        meta = try c.get(.meta, Meta(now: Date(timeIntervalSince1970: 0)))
        material = try c.get(.material, "")
        line = try c.get(.line, "")
        colourName = try c.get(.colourName, "")
        colourHex = try c.get(.colourHex, "9A9A9A")
        level = try c.get(.level, Level.full.rawValue)
        brand = try c.get(.brand, "")
        shop = try c.get(.shop, "")
        place = try c.get(.place, SpoolPlace.shelf.rawValue)
        note = try c.get(.note, "")
    }
    /// A level this version does not know (written by a newer one) reads as Full and is written back as it was.
    public var levelValue: Level { Level(rawValue: level) ?? .full }
    public var placeValue: SpoolPlace { SpoolPlace(rawValue: place) ?? .shelf }
    /// "PLA Yellow" — material and colour, the words a print keeps.
    public var title: String { [material, colourName].map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }.joined(separator: " ") }
    /// "Bambu Lab · PLA Basic" — nil when neither is known.
    public var makerLine: String? {
        let parts = [brand, line].map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}

// MARK: - A thing waiting to be printed

/// Where a thing on the waiting list comes from.
public enum Source: String, CaseIterable, Identifiable, Sendable {
    case fusion, download, builds, idea
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .fusion: "Fusion"
        case .download: "Download"
        case .builds: "3D Builds"
        case .idea: "Idea"
        }
    }
    /// SF Symbol.
    public var symbol: String {
        switch self {
        case .fusion: "cube.fill"
        case .download: "arrow.down.circle.fill"
        case .builds: "sparkles"
        case .idea: "lightbulb.fill"
        }
    }
}

public struct Thing: Record, Sendable {
    public static let kindName = "Thing"
    public var id: String
    public var meta: Meta
    public var name: String
    public var forWhom: String
    public var source: String
    /// A web link to the model.
    public var link: String
    /// The name of the model's file on the Mac it was picked on (the way back to the file itself stays on that Mac).
    public var fileName: String
    public var note: String
    /// His own order: smaller is further up.
    public var order: Double
    /// How long the print takes, when known (he picked it, or the program that made the file guessed it).
    public var printSeconds: Int?
    /// The moment he started printing it; nil while it only waits.
    public var startedAt: Date?

    public init(id: String = newID("thing"), name: String, forWhom: String = "", source: Source = .idea, link: String = "", fileName: String = "",
                note: String = "", order: Double = 0, printSeconds: Int? = nil, startedAt: Date? = nil, now: Date = .stamp) {
        self.id = id; meta = Meta(now: now); self.name = name; self.forWhom = forWhom; self.source = source.rawValue
        self.link = link; self.fileName = fileName; self.note = note; self.order = order
        self.printSeconds = printSeconds; self.startedAt = startedAt
    }
    enum CodingKeys: String, CodingKey { case id, meta, name, forWhom, source, link, fileName, note, order, printSeconds, startedAt }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        meta = try c.get(.meta, Meta(now: Date(timeIntervalSince1970: 0)))
        name = try c.get(.name, "")
        forWhom = try c.get(.forWhom, "")
        source = try c.get(.source, Source.idea.rawValue)
        link = try c.get(.link, "")
        fileName = try c.get(.fileName, "")
        note = try c.get(.note, "")
        order = try c.get(.order, 0)
        printSeconds = try c.opt(.printSeconds)
        startedAt = try c.opt(.startedAt)
    }
    /// The moment the print should be finished: only while it is printing and its time is known.
    public var doneAt: Date? {
        guard let startedAt, let printSeconds, printSeconds > 0 else { return nil }
        return startedAt.addingTimeInterval(TimeInterval(printSeconds))
    }
    public var isPrinting: Bool { startedAt != nil }
    public var sourceValue: Source { Source(rawValue: source) ?? .idea }
    /// The link as an address that can be opened; nil when it is not one.
    public var linkURL: URL? { Link.url(link) }
}

public enum Link {
    /// "printables.com/model/1" → https://printables.com/model/1. Only web addresses count.
    public static func url(_ text: String) -> URL? {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty, !t.contains(" ") else { return nil }
        let full = t.contains("://") ? t : "https://" + t
        guard let u = URL(string: full), let scheme = u.scheme?.lowercased(), scheme == "http" || scheme == "https",
              let host = u.host, host.contains(".") else { return nil }
        return u
    }
}

// MARK: - A print

/// The supports a print was made with.
public enum Supports: String, CaseIterable, Identifiable, Sendable {
    case none, normal, tree
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .none: "None"
        case .normal: "Normal"
        case .tree: "Tree"
        }
    }
}

public struct PrintRecord: Record, Sendable {
    public static let kindName = "Print"
    public var id: String
    public var meta: Meta
    public var name: String
    /// The day it was printed, "2026-12-26".
    public var day: String
    public var forWhom: String
    /// The spool it was printed with, while that spool is still in the list.
    public var spoolID: String?
    /// "PLA Yellow" — kept as words, so the print still says it after the spool is removed.
    public var spoolText: String
    public var layerHeight: Double?
    /// nil = not known.
    public var supports: String?
    public var sideDown: String
    /// The profile's name in Bambu Studio: "0.20mm Standard @BBL X1C".
    public var profile: String
    public var seconds: Int?
    public var grams: Double?
    public var worked: Bool
    public var wrongFirst: String
    public var link: String
    /// The name of the file the values came from.
    public var fileName: String
    /// His photo of the result: a file name in the Photos folder.
    public var photo: String?
    /// The small picture from the print file: a file name in the Photos folder.
    public var filePicture: String?

    public init(id: String = newID("print"), name: String, day: String = Day.today, forWhom: String = "", spoolID: String? = nil, spoolText: String = "",
                layerHeight: Double? = nil, supports: Supports? = nil, sideDown: String = "", profile: String = "", seconds: Int? = nil,
                grams: Double? = nil, worked: Bool = true, wrongFirst: String = "", link: String = "", fileName: String = "",
                photo: String? = nil, filePicture: String? = nil, now: Date = .stamp) {
        self.id = id; meta = Meta(now: now); self.name = name; self.day = day; self.forWhom = forWhom; self.spoolID = spoolID
        self.spoolText = spoolText; self.layerHeight = layerHeight; self.supports = supports?.rawValue; self.sideDown = sideDown
        self.profile = profile; self.seconds = seconds; self.grams = grams; self.worked = worked; self.wrongFirst = wrongFirst
        self.link = link; self.fileName = fileName; self.photo = photo; self.filePicture = filePicture
    }
    enum CodingKeys: String, CodingKey {
        case id, meta, name, day, forWhom, spoolID, spoolText, layerHeight, supports, sideDown, profile, seconds, grams, worked, wrongFirst, link, fileName, photo, filePicture
    }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        meta = try c.get(.meta, Meta(now: Date(timeIntervalSince1970: 0)))
        name = try c.get(.name, "")
        day = try c.get(.day, "")
        forWhom = try c.get(.forWhom, "")
        spoolID = try c.opt(.spoolID)
        spoolText = try c.get(.spoolText, "")
        layerHeight = try c.opt(.layerHeight)
        supports = try c.opt(.supports)
        sideDown = try c.get(.sideDown, "")
        profile = try c.get(.profile, "")
        seconds = try c.opt(.seconds)
        grams = try c.opt(.grams)
        worked = try c.get(.worked, true)
        wrongFirst = try c.get(.wrongFirst, "")
        link = try c.get(.link, "")
        fileName = try c.get(.fileName, "")
        photo = try c.opt(.photo)
        filePicture = try c.opt(.filePicture)
    }
    public var supportsValue: Supports? { supports.flatMap(Supports.init(rawValue:)) }
    public var linkURL: URL? { Link.url(link) }
    /// The picture a tile shows: his photo, else the print file's own small picture.
    public var picture: String? { photo ?? filePicture }
}

// MARK: - Words for figures

public enum Words {
    /// 5400 → "1 h 30 min"; 2700 → "45 min"; 7200 → "2 h".
    public static func time(seconds: Int) -> String {
        let minutes = max(0, Int((Double(seconds) / 60).rounded()))
        let h = minutes / 60, m = minutes % 60
        if h == 0 { return "\(m) min" }
        return m == 0 ? "\(h) h" : "\(h) h \(m) min"
    }
    /// 45 → "45 g"; 45.12 → "45 g"; 4.5 → "4.5 g".
    public static func grams(_ g: Double) -> String {
        g < 10 && g != g.rounded() ? String(format: "%.1f g", g) : "\(Int(g.rounded())) g"
    }
    /// 0.2 → "0.20 mm".
    public static func layer(_ mm: Double) -> String { String(format: "%.2f mm", mm) }
}

// MARK: - Everything

public struct ShopData: Codable, Equatable, Sendable {
    /// 2 (0.2): a thing keeps how long its print takes and when it was started.
    public static let currentFormat = 2
    public var format: Int
    public var spools: [Spool]
    public var things: [Thing]
    public var prints: [PrintRecord]
    /// Records this version could not read, kept exactly as they were in the file and written back untouched.
    public var unreadableSpools: [JSONValue]
    public var unreadableThings: [JSONValue]
    public var unreadablePrints: [JSONValue]

    public init(spools: [Spool] = [], things: [Thing] = [], prints: [PrintRecord] = []) {
        format = ShopData.currentFormat
        self.spools = spools; self.things = things; self.prints = prints
        unreadableSpools = []; unreadableThings = []; unreadablePrints = []
    }
    enum CodingKeys: String, CodingKey { case format, spools, things, prints }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        format = try c.get(.format, 1)
        let a: (items: [Spool], unreadable: [JSONValue]) = try c.lossy(.spools)
        let b: (items: [Thing], unreadable: [JSONValue]) = try c.lossy(.things)
        let p: (items: [PrintRecord], unreadable: [JSONValue]) = try c.lossy(.prints)
        spools = a.items; unreadableSpools = a.unreadable
        things = b.items; unreadableThings = b.unreadable
        prints = p.items; unreadablePrints = p.unreadable
    }
    public func encode(to e: Encoder) throws {
        var c = e.container(keyedBy: CodingKeys.self)
        try c.encode(max(format, ShopData.currentFormat), forKey: .format)
        var a = c.nestedUnkeyedContainer(forKey: .spools)
        for x in spools { try a.encode(x) }; for x in unreadableSpools { try a.encode(x) }
        var b = c.nestedUnkeyedContainer(forKey: .things)
        for x in things { try b.encode(x) }; for x in unreadableThings { try b.encode(x) }
        var p = c.nestedUnkeyedContainer(forKey: .prints)
        for x in prints { try p.encode(x) }; for x in unreadablePrints { try p.encode(x) }
    }

    /// A file written by a newer version of the app: this version shows it but never writes over it.
    public var isFromNewerVersion: Bool { format > ShopData.currentFormat }

    /// In the spool box first (place 1 to 4), then the shelf by material and colour; empty ones last.
    public var liveSpools: [Spool] {
        func rank(_ s: Spool) -> Int { s.levelValue == .empty ? 2 : s.placeValue.inBox ? 0 : 1 }
        return spools.filter { !$0.isRemoved }.sorted {
            (rank($0), $0.placeValue.inBox ? $0.place : "", $0.title.lowercased(), $0.id) < (rank($1), $1.placeValue.inBox ? $1.place : "", $1.title.lowercased(), $1.id)
        }
    }
    /// His own order.
    public var liveThings: [Thing] {
        things.filter { !$0.isRemoved }.sorted { ($0.order, $0.meta.createdAt, $0.id) < ($1.order, $1.meta.createdAt, $1.id) }
    }
    /// Newest first.
    public var livePrints: [PrintRecord] {
        prints.filter { !$0.isRemoved }.sorted { ($0.day, $0.meta.createdAt, $0.id) > ($1.day, $1.meta.createdAt, $1.id) }
    }
    public func spool(_ id: String?) -> Spool? { id.flatMap { id in spools.first { $0.id == id && !$0.isRemoved } } }
    public func thing(_ id: String) -> Thing? { things.first { $0.id == id && !$0.isRemoved } }
    public func print(_ id: String) -> PrintRecord? { prints.first { $0.id == id && !$0.isRemoved } }

    /// The names typed under "For whom" so far, most used first — offered as buttons, so a name is typed once.
    public var people: [String] {
        var n: [String: Int] = [:]
        for t in things where !t.isRemoved { let w = t.forWhom.trimmingCharacters(in: .whitespaces); if !w.isEmpty { n[w, default: 0] += 1 } }
        for p in prints where !p.isRemoved { let w = p.forWhom.trimmingCharacters(in: .whitespaces); if !w.isEmpty { n[w, default: 0] += 1 } }
        return n.sorted { ($1.value, $0.key.lowercased()) < ($0.value, $1.key.lowercased()) }.map(\.key)
    }
    /// The order number for a thing added at the end of the list.
    public var nextOrder: Double { (liveThings.map(\.order).max() ?? 0) + 1 }

    /// The list after a drag: every thing gets its place as its order number. Returns only the things that changed.
    public func reordered(_ ids: [String]) -> [Thing] {
        var out: [Thing] = []
        for (i, id) in ids.enumerated() {
            guard var t = thing(id) else { continue }
            let want = Double(i + 1)
            if t.order != want { t.order = want; out.append(t) }
        }
        return out
    }

    /// Two copies of the file become one: the newest change per record wins.
    public static func merged(_ a: ShopData, _ b: ShopData) -> ShopData {
        var out = a
        out.format = max(a.format, b.format)
        out.spools = mergeRecords(a.spools, b.spools)
        out.things = mergeRecords(a.things, b.things)
        out.prints = mergeRecords(a.prints, b.prints)
        out.unreadableSpools = keepOnce(a.unreadableSpools + b.unreadableSpools)
        out.unreadableThings = keepOnce(a.unreadableThings + b.unreadableThings)
        out.unreadablePrints = keepOnce(a.unreadablePrints + b.unreadablePrints)
        return out
    }
    private static func keepOnce(_ list: [JSONValue]) -> [JSONValue] {
        var out: [JSONValue] = []
        for v in list where !out.contains(v) { out.append(v) }
        return out
    }
}
