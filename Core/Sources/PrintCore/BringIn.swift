import Foundation

// Bringing older prints and spools in, once. A file named "Bring in.json" in the app's iCloud folder is read,
// its spools, things and prints are merged in, and the file is renamed "Brought in <day>.json".
// The file has the very shape of the app's own file (format 1: "spools", "things", "prints"). Every record keeps
// the id and the moment the file gives it, so bringing the same file in twice — or on two devices — is the same
// as once, and anything changed in the app afterwards stays (it is newer).

public enum BringIn {
    public static let fileName = "Bring in.json"

    public struct Outcome: Equatable, Sendable {
        public var data: ShopData
        /// "5 spools and 8 prints came in from your notes."
        public var line: String {
            func n(_ count: Int, _ one: String, _ many: String) -> String? { count == 0 ? nil : "\(count) \(count == 1 ? one : many)" }
            let parts = [n(data.spools.count, "spool", "spools"), n(data.things.count, "thing to print", "things to print"), n(data.prints.count, "print", "prints")].compactMap { $0 }
            let what: String
            switch parts.count {
            case 0: what = "Nothing"
            case 1: what = parts[0]
            default: what = parts.dropLast().joined(separator: ", ") + " and " + parts.last!
            }
            return what + " came in from your notes."
        }
    }

    public enum Problem: Error, Equatable {
        case notReadable
        case newer(Int)
    }

    public static func doneName(day: String = Day.today) -> String { "Brought in \(day).json" }

    public static func read(_ raw: Data) throws -> Outcome {
        guard let top = try? JSONSerialization.jsonObject(with: raw) as? [String: Any],
              top["spools"] != nil || top["things"] != nil || top["prints"] != nil else { throw Problem.notReadable }
        if let f = top["format"] as? Int, f > ShopData.currentFormat { throw Problem.newer(f) }
        guard let data = try? JSONDecoder.app.decode(ShopData.self, from: raw),
              data.unreadableSpools.isEmpty, data.unreadableThings.isEmpty, data.unreadablePrints.isEmpty else { throw Problem.notReadable }
        return Outcome(data: data)
    }
}
