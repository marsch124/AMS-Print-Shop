import XCTest
@testable import PrintCore

// "How it works" is read in a minute: short parts, one sentence a line; every sign has a meaning.
final class GuideTests: XCTestCase {
    func testEveryPartIsShort() {
        XCTAssertFalse(Guide.parts.isEmpty)
        for part in Guide.parts {
            XCTAssertTrue((2...5).contains(part.lines.count), "\(part.title): \(part.lines.count) lines")
            for line in part.lines {
                XCTAssertLessThanOrEqual(line.count, 110, "too long: \(line)")
                XCTAssertTrue(line.hasSuffix("."), "one sentence: \(line)")
            }
        }
        XCTAssertEqual(Set(Guide.parts.map(\.id)).count, Guide.parts.count)
    }

    func testEverySignHasANameAndAMeaning() {
        XCTAssertGreaterThanOrEqual(Guide.signs.count, 8)
        for s in Guide.signs {
            XCTAssertFalse(s.name.isEmpty); XCTAssertFalse(s.meaning.isEmpty); XCTAssertFalse(s.symbol.isEmpty)
            XCTAssertEqual(s.hex.count, 6)
        }
        XCTAssertEqual(Set(Guide.signs.map(\.id)).count, Guide.signs.count)
        // One mark, one meaning: no symbol stands for two different things.
        let symbols = Guide.signs.map(\.symbol)
        let twice = Dictionary(grouping: symbols, by: { $0 }).filter { $0.value.count > 1 }.keys
        XCTAssertTrue(twice.isEmpty,
                      "used twice: \(twice)")
    }

    func testWhatsNewNamesThisVersion() {
        XCTAssertEqual(ChangeLog.newest.version, Guide.appVersion)
        XCTAssertFalse((ChangeLog.newest.new + ChangeLog.newest.changed + ChangeLog.newest.fixed).isEmpty)
    }
}
