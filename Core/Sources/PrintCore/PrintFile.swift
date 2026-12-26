import Foundation

// What a print file from Bambu Studio says about a print. A .3mf is a zip; inside:
//   Metadata/project_settings.config  JSON: layer_height, enable_support, support_type, print_settings_id,
//                                     filament_type [..], filament_colour [..], filament_settings_id [..]
//   Metadata/slice_info.config        XML: per plate — prediction (seconds), weight (grams), support_used,
//                                     and the filaments used. ONLY in a file saved after "Slice plate";
//                                     a project saved without slicing has just its header.
//   Metadata/plate_<n>.png            the small picture of the plate
//   3D/3dmodel.model                  XML: <metadata name="Title">
// Checked against real files written by Bambu Studio 1.9. Everything is optional: what the file does not say
// stays empty and is typed by hand.

public struct PrintFile: Equatable, Sendable {
    public struct Plate: Equatable, Sendable, Identifiable {
        public var index: Int
        public var seconds: Int?
        public var grams: Double?
        public var supportUsed: Bool?
        public var material: String?
        public var colourHex: String?
        public var id: Int { index }
    }
    public var name: String
    public var fileName: String
    public var layerHeight: Double?
    public var supports: Supports?
    public var profile: String
    public var material: String
    public var colourHex: String
    /// The plates that were sliced (with time and grams). Empty for a project saved without slicing.
    public var plates: [Plate]
    /// The entry holding each plate's small picture.
    public var pictureEntries: [Int: String]

    public enum Problem: Error, Equatable {
        /// Not a zip at all, or a zip that is no print file.
        case notAPrintFile
    }

    /// Time and grams are in the file.
    public var isSliced: Bool { plates.contains { $0.seconds != nil || $0.grams != nil } }

    /// What one plate says, with the project's own values where the plate has none.
    public func supports(plate: Plate?) -> Supports? {
        guard let used = plate?.supportUsed else { return supports }
        if !used { return Supports.none }
        return supports == .tree ? .tree : .normal
    }

    public static func read(_ data: Data, fileName: String) throws -> PrintFile {
        guard let zip = try? ZipFile(data) else { throw Problem.notAPrintFile }
        let hasSettings = zip.has("Metadata/project_settings.config"), hasSlice = zip.has("Metadata/slice_info.config")
        guard hasSettings || hasSlice || zip.has("3D/3dmodel.model") else { throw Problem.notAPrintFile }
        var out = PrintFile(name: niceName(fileName), fileName: fileName, layerHeight: nil, supports: nil, profile: "", material: "", colourHex: "", plates: [], pictureEntries: [:])

        if let raw = zip.read("Metadata/project_settings.config"), let json = try? JSONSerialization.jsonObject(with: raw) as? [String: Any] {
            func text(_ key: String) -> String? {
                if let s = json[key] as? String { return s }
                if let a = json[key] as? [Any], let s = a.first as? String { return s }
                return nil
            }
            out.layerHeight = text("layer_height").flatMap(Double.init).flatMap { $0 > 0 && $0 < 2 ? $0 : nil }
            if let on = text("enable_support") {
                if on == "1" || on.lowercased() == "true" { out.supports = (text("support_type") ?? "").lowercased().contains("tree") ? .tree : .normal }
                else { out.supports = Supports.none }
            }
            out.profile = text("print_settings_id") ?? ""
            out.material = text("filament_type") ?? ""
            out.colourHex = hex(text("filament_colour"))
        }
        if let raw = zip.read("Metadata/slice_info.config") {
            let reader = SliceInfoReader()
            let parser = XMLParser(data: raw)
            parser.delegate = reader
            if parser.parse() { out.plates = reader.plates.filter { $0.seconds != nil || $0.grams != nil } }
        }
        if let first = out.plates.first {
            if out.material.isEmpty, let m = first.material { out.material = m }
            if out.colourHex.isEmpty, let c = first.colourHex { out.colourHex = c }
        }
        for e in zip.entries where e.name.hasPrefix("Metadata/plate_") && e.name.hasSuffix(".png") {
            let middle = e.name.dropFirst("Metadata/plate_".count).dropLast(4)
            if let n = Int(middle) { out.pictureEntries[n] = e.name }
        }
        // The title the designer gave it, when there is one; else the file's name.
        if let raw = zip.read("3D/3dmodel.model", limit: 64_000_000) {
            let head = String(decoding: raw.prefix(6000), as: UTF8.self)
            if let a = head.range(of: "<metadata name=\"Title\">"), let b = head.range(of: "</metadata>", range: a.upperBound..<head.endIndex) {
                let title = unescape(String(head[a.upperBound..<b.lowerBound])).trimmingCharacters(in: .whitespacesAndNewlines)
                if !title.isEmpty, title.count <= 120 { out.name = title }
            }
        }
        return out
    }

    /// The small picture of a plate (plate 1 when that plate has none).
    public static func picture(_ data: Data, file: PrintFile, plate: Int?) -> Data? {
        guard let zip = try? ZipFile(data) else { return nil }
        let entry = plate.flatMap { file.pictureEntries[$0] } ?? file.pictureEntries[1] ?? file.pictureEntries.sorted { $0.key < $1.key }.first?.value
        return entry.flatMap { zip.read($0) }
    }

    /// "Wall_Hook+v2.gcode.3mf" → "Wall Hook v2".
    public static func niceName(_ fileName: String) -> String {
        var n = (fileName as NSString).lastPathComponent
        for ext in [".gcode.3mf", ".3mf"] where n.lowercased().hasSuffix(ext) { n = String(n.dropLast(ext.count)); break }
        n = n.replacingOccurrences(of: "_", with: " ").replacingOccurrences(of: "+", with: " ")
        while n.contains("  ") { n = n.replacingOccurrences(of: "  ", with: " ") }
        n = n.trimmingCharacters(in: .whitespaces)
        return n.isEmpty ? "Print" : n
    }

    /// "#F4EE2AFF" → "F4EE2A"; anything else → "".
    static func hex(_ text: String?) -> String {
        guard var t = text?.trimmingCharacters(in: .whitespaces).uppercased() else { return "" }
        if t.hasPrefix("#") { t.removeFirst() }
        if t.count == 8 { t = String(t.prefix(6)) }
        return t.count == 6 && t.allSatisfy(\.isHexDigit) ? t : ""
    }

    private static func unescape(_ s: String) -> String {
        s.replacingOccurrences(of: "&lt;", with: "<").replacingOccurrences(of: "&gt;", with: ">").replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&apos;", with: "'").replacingOccurrences(of: "&amp;", with: "&")
    }
}

private final class SliceInfoReader: NSObject, XMLParserDelegate {
    var plates: [PrintFile.Plate] = []
    private var current: PrintFile.Plate?

    func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?, qualifiedName: String?, attributes a: [String: String] = [:]) {
        switch name {
        case "plate": current = PrintFile.Plate(index: plates.count + 1)
        case "metadata":
            guard current != nil, let key = a["key"], let value = a["value"] else { return }
            switch key {
            case "index": if let n = Int(value), n > 0 { current?.index = n }
            case "prediction": if let n = Double(value), n > 0, n < 60 * 60 * 24 * 60 { current?.seconds = Int(n) }
            case "weight": if let g = Double(value), g > 0, g < 100_000 { current?.grams = g }
            case "support_used": current?.supportUsed = value.lowercased() == "true"
            default: break
            }
        case "filament":
            guard current != nil, current?.material == nil else { return }
            current?.material = a["type"]
            let c = PrintFile.hex(a["color"])
            if !c.isEmpty { current?.colourHex = c }
        default: break
        }
    }
    func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?, qualifiedName: String?) {
        if name == "plate", let c = current { plates.append(c); current = nil }
    }
}

/// Naming a colour from its value, so a spool or a print file's colour reads as a word.
public enum ColourName {
    private static let known: [(String, Int, Int, Int)] = [
        ("White", 255, 255, 255), ("Black", 20, 20, 20), ("Grey", 140, 140, 140), ("Silver", 195, 195, 200),
        ("Red", 215, 35, 35), ("Orange", 245, 130, 20), ("Yellow", 245, 225, 40), ("Green", 30, 160, 70),
        ("Light green", 150, 215, 90), ("Blue", 20, 90, 200), ("Light blue", 110, 180, 240), ("Dark blue", 10, 45, 90),
        ("Purple", 120, 60, 180), ("Pink", 240, 120, 170), ("Brown", 125, 80, 45), ("Beige", 230, 215, 185), ("Natural", 232, 225, 205),
    ]
    /// The nearest plain colour word for "F4EE2A".
    public static func nearest(_ hex: String) -> String {
        guard hex.count == 6, let v = Int(hex, radix: 16) else { return "" }
        let r = v >> 16 & 255, g = v >> 8 & 255, b = v & 255
        return known.min { d($0, r, g, b) < d($1, r, g, b) }?.0 ?? ""
    }
    private static func d(_ k: (String, Int, Int, Int), _ r: Int, _ g: Int, _ b: Int) -> Int {
        (k.1 - r) * (k.1 - r) + (k.2 - g) * (k.2 - g) + (k.3 - b) * (k.3 - b)
    }
    /// The colours offered as buttons when a spool is added.
    public static let palette: [(name: String, hex: String)] = [
        ("White", "FFFFFF"), ("Black", "161616"), ("Grey", "8E8E8E"), ("Red", "D62828"), ("Orange", "F58220"), ("Yellow", "F4EE2A"),
        ("Green", "1FA046"), ("Blue", "0056B8"), ("Dark blue", "042F56"), ("Purple", "7A3CB4"), ("Pink", "F078AA"), ("Natural", "E8E1CD"),
    ]
}
