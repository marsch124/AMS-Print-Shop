import XCTest
@testable import PrintCore

// Nothing is lost when two copies of the file meet, when a file is brought in, or when a copy is put back.
// All values invented.
final class StoreSafetyTests: XCTestCase {
    private let t0 = Date(timeIntervalSince1970: 1_790_000_000)
    private func sample() -> ShopData { ShopData.sample(now: Date(timeIntervalSince1970: 1_798_000_000), calendar: Calendar(identifier: .gregorian)) }

    func testTheNewestChangeOfARecordWinsOnEveryDevice() {
        var phone = Spool(id: "s1", material: "PLA", colourName: "Green", level: .full, now: t0)
        var mac = phone
        phone.level = Level.half.rawValue; phone.meta.modifiedAt = t0.addingTimeInterval(60)
        mac.level = Level.low.rawValue; mac.meta.modifiedAt = t0.addingTimeInterval(120)
        let a = ShopData.merged(ShopData(spools: [phone]), ShopData(spools: [mac]))
        let b = ShopData.merged(ShopData(spools: [mac]), ShopData(spools: [phone]))
        XCTAssertEqual(a, b, "the same on every device, whichever copy comes first")
        XCTAssertEqual(a.spools[0].levelValue, .low)
    }

    func testARemovedPrintStaysRemoved() {
        var p = PrintRecord(id: "p1", name: "Hook", day: "2026-07-01", now: t0)
        let old = p
        p.meta.deletedAt = t0.addingTimeInterval(60); p.meta.modifiedAt = t0.addingTimeInterval(60)
        let merged = ShopData.merged(ShopData(prints: [old]), ShopData(prints: [p]))
        XCTAssertTrue(merged.prints[0].isRemoved)
        XCTAssertTrue(merged.livePrints.isEmpty)
        XCTAssertFalse(merged.holdsNothing, "the tombstone is what carries the removal to the other devices")
    }

    func testAnUnreadableRecordIsKeptAsItIs() throws {
        let text = """
        {"format":1,"spools":[],"things":[],"prints":[{"id":"ok","name":"Hook","day":"2026-07-01","grams":44},
        {"id":"odd","day":20260701,"grams":"many"}]}
        """
        let d = try JSONDecoder.app.decode(ShopData.self, from: Data(text.utf8))
        XCTAssertEqual(d.prints.count, 1)
        XCTAssertEqual(d.unreadablePrints.count, 1)
        let again = try JSONDecoder.app.decode(ShopData.self, from: JSONEncoder.app.encode(d))
        XCTAssertEqual(again.unreadablePrints, d.unreadablePrints, "written back untouched")
        XCTAssertEqual(again.prints.count, 1)
    }

    func testAFileFromANewerVersionIsKnown() throws {
        let d = try JSONDecoder.app.decode(ShopData.self, from: Data(#"{"format":9,"prints":[]}"#.utf8))
        XCTAssertTrue(d.isFromNewerVersion)
        XCTAssertFalse(ShopData().isFromNewerVersion)
        XCTAssertTrue(ShopData().holdsNothing)
    }

    func testEverythingComesBackFromTheFileAsItWas() throws {
        let d = sample()
        let back = try JSONDecoder.app.decode(ShopData.self, from: JSONEncoder.app.encode(d))
        XCTAssertEqual(back, d)
    }

    func testPuttingACopyBackHoldsOnEveryDevice() {
        let copy = sample()
        var now = copy
        now.prints[0].name = "Changed later"; now.prints[0].meta.modifiedAt = t0.addingTimeInterval(9_000_000)
        now.spools.append(Spool(id: "extra", material: "ABS", now: t0.addingTimeInterval(9_000_000)))
        let stamp = t0.addingTimeInterval(9_500_000)
        let out = DataGuard.restored(copy: copy, current: now, now: stamp)
        XCTAssertEqual(out.removed, 1)
        XCTAssertTrue(out.data.spools.first { $0.id == "extra" }!.isRemoved)
        // Another device still has the unwanted newer print: the restored one wins the merge.
        let merged = ShopData.merged(now, out.data)
        XCTAssertEqual(merged.print(copy.prints[0].id)?.name, copy.prints[0].name)
        XCTAssertNil(merged.spool("extra"))
        XCTAssertTrue(DataGuard.bytesHold(try! JSONEncoder.app.encode(out.data), out.data))
    }

    func testBringingInTwiceIsOnceAndLaterChangesStay() throws {
        let file = sample()
        let raw = try JSONEncoder.app.encode(file)
        let first = ShopData.merged(ShopData(), try BringIn.read(raw).data)
        XCTAssertEqual(first.livePrints.count, 5)
        var changed = first
        changed.spools[0].level = Level.low.rawValue; changed.spools[0].meta.modifiedAt = Date(timeIntervalSince1970: 1_799_000_000)
        let second = ShopData.merged(changed, try BringIn.read(raw).data)
        XCTAssertEqual(second.spools.count, 5)
        XCTAssertEqual(second.spools[0].levelValue, .low, "what was changed in the app afterwards stays")
        XCTAssertEqual(try BringIn.read(raw).line, "5 spools, 4 things to print and 5 prints came in from your notes.")
        XCTAssertThrowsError(try BringIn.read(Data("{\"hello\":1}".utf8)))
        XCTAssertThrowsError(try BringIn.read(Data(#"{"format":9,"prints":[]}"#.utf8))) { XCTAssertEqual($0 as? BringIn.Problem, .newer(9)) }
    }
}
