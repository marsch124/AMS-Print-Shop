import Foundation

// Finding a print again: words typed into the search field, and three quick picks (a spool, a person, "went wrong").

public struct PrintSearch: Equatable, Sendable {
    /// Words typed: every word must be found somewhere in the print (name, spool and material, for whom, what went
    /// wrong first, side down, profile, file name). Capitals and accents do not matter.
    public var text: String
    /// "PLA Yellow": only prints made with that spool.
    public var spool: String?
    /// Only prints for that person.
    public var whom: String?
    /// Only prints that did not work, or that say what went wrong first.
    public var wentWrong: Bool

    public init(text: String = "", spool: String? = nil, whom: String? = nil, wentWrong: Bool = false) {
        self.text = text; self.spool = spool; self.whom = whom; self.wentWrong = wentWrong
    }

    /// Something is asked for.
    public var isOn: Bool { !words.isEmpty || spool != nil || whom != nil || wentWrong }

    static func fold(_ s: String) -> String { s.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil) }
    var words: [String] { PrintSearch.fold(text).split(whereSeparator: { $0.isWhitespace }).map(String.init) }

    public func matches(_ p: PrintRecord, in data: ShopData) -> Bool {
        let spoolWords = data.spoolWords(p)
        if let spool, spoolWords != spool { return false }
        if let whom, p.forWhom.trimmingCharacters(in: .whitespaces) != whom { return false }
        if wentWrong, !p.wentWrong { return false }
        let words = self.words
        guard !words.isEmpty else { return true }
        let hay = PrintSearch.fold([p.name, spoolWords, p.spoolText, data.spool(p.spoolID)?.line ?? "", p.forWhom, p.wrongFirst, p.sideDown, p.profile, p.fileName,
                                    p.worked ? "" : "did not work"].joined(separator: "\n"))
        return words.allSatisfy { hay.contains($0) }
    }
}

public extension PrintRecord {
    /// It did not work, or it says what went wrong before it worked.
    var wentWrong: Bool { !worked || !wrongFirst.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
}

public extension ShopData {
    /// The words for a print's spool: the spool's own while it is in the list, else the words the print kept.
    func spoolWords(_ p: PrintRecord) -> String {
        (spool(p.spoolID)?.title ?? p.spoolText).trimmingCharacters(in: .whitespaces)
    }
    /// The prints that match, newest first.
    func prints(matching search: PrintSearch) -> [PrintRecord] {
        search.isOn ? livePrints.filter { search.matches($0, in: self) } : livePrints
    }
    /// Every spool a print was made with, by name — the picks of the spool filter.
    var printSpools: [String] {
        Array(Set(livePrints.map(spoolWords).filter { !$0.isEmpty })).sorted { $0.lowercased() < $1.lowercased() }
    }
    /// Every person a print was made for — the picks of the "for whom" filter.
    var printPeople: [String] {
        Array(Set(livePrints.map { $0.forWhom.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty })).sorted { $0.lowercased() < $1.lowercased() }
    }
}
