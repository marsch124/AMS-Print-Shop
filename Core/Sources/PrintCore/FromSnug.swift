import Foundation

// A print file made in AMS Snug GridFit (his Fusion add-in) lands on the waiting list by itself.
// The add-in writes one small file per print file into the folder "From Snug GridFit" of the app's iCloud folder:
//   {"kind":"snug-print-file","name":"Battery bin","count":2,"fileName":"2x Battery bin (1x2, gap 0.5).3mf",
//    "seconds":3900,"grams":38,"at":"2026-12-26T18:00:00.000Z"}
// The app turns each into a thing to print and then removes the small file. The thing's id comes from the file's
// name, so two devices taking the same file in make one thing, and a thing removed in the app stays removed.

public enum FromSnug {
    public static let folder = "From Snug GridFit"

    public struct Note: Equatable, Sendable {
        /// The small file's name without ".json".
        public var key: String
        public var name: String
        public var count: Int
        public var fileName: String
        public var seconds: Int?
        public var grams: Double?
        public var at: Date
        public init(key: String, name: String, count: Int = 1, fileName: String = "", seconds: Int? = nil, grams: Double? = nil, at: Date) {
            self.key = key; self.name = name; self.count = count; self.fileName = fileName; self.seconds = seconds; self.grams = grams; self.at = at
        }
    }

    /// Nil when the bytes are not such a file (or it has no name).
    public static func read(_ raw: Data, key: String, now: Date = .stamp) -> Note? {
        guard let top = try? JSONSerialization.jsonObject(with: raw) as? [String: Any], top["kind"] as? String == "snug-print-file",
              let name = (top["name"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty else { return nil }
        func number(_ k: String) -> Double? { (top[k] as? NSNumber).map(\.doubleValue).flatMap { $0.isFinite ? $0 : nil } }
        let at = (top["at"] as? String).flatMap { ISO8601DateFormatter.snug.date(from: $0) ?? ISO8601DateFormatter().date(from: $0) } ?? now
        let seconds = number("seconds").flatMap { $0 > 0 && $0 < 60 * 60 * 24 * 30 ? Int($0) : nil }
        let grams = number("grams").flatMap { $0 > 0 && $0 < 100_000 ? $0 : nil }
        return Note(key: key, name: String(name.prefix(200)), count: Int(max(1, min(999, (number("count") ?? 1).rounded(.down)))),
                    fileName: String(((top["fileName"] as? String) ?? "").prefix(300)), seconds: seconds, grams: grams, at: min(at, now))
    }

    public static func id(_ key: String) -> String {
        "thing-snug-" + String(key.unicodeScalars.filter { CharacterSet.alphanumerics.contains($0) || $0 == "-" }.map(Character.init)).prefix(80)
    }

    public static func thing(_ n: Note, order: Double) -> Thing {
        var note = "From Snug GridFit."
        if let g = n.grams { note += " About " + Words.grams(g) + (n.count > 1 ? " in all." : ".") }
        return Thing(id: id(n.key), name: n.count > 1 ? "\(n.count)x \(n.name)" : n.name, source: .fusion, fileName: n.fileName, note: note,
                     order: order, printSeconds: n.seconds, now: n.at)
    }
}

extension ISO8601DateFormatter {
    static let snug: ISO8601DateFormatter = { let f = ISO8601DateFormatter(); f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]; return f }()
}

public extension ShopData {
    /// The things that come in from Snug GridFit's small files. Not again when the file was taken in before (even
    /// if the thing was removed since), and not when the same thing — same name, same file — is already waiting.
    func takingIn(_ notes: [FromSnug.Note]) -> (data: ShopData, added: [Thing]) {
        var out = self
        var added: [Thing] = []
        for n in notes.sorted(by: { ($0.at, $0.key) < ($1.at, $1.key) }) {
            let t = FromSnug.thing(n, order: out.nextOrder)
            if out.things.contains(where: { $0.id == t.id }) { continue }
            if out.liveThings.contains(where: { $0.name == t.name && $0.fileName == t.fileName }) { continue }
            out.things.append(t); added.append(t)
        }
        return (out, added)
    }
}
