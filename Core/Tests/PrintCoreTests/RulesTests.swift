import XCTest
import Compression
@testable import PrintCore

// The small rules: how full, the order of the lists, the words for figures, and what a print file says.
final class RulesTests: XCTestCase {
    private let t0 = Date(timeIntervalSince1970: 1_790_000_000)

    func testPercentLeftBecomesOneOfFourSteps() {
        XCTAssertEqual(Level.from(percent: 100), .full); XCTAssertEqual(Level.from(percent: 75), .full)
        XCTAssertEqual(Level.from(percent: 74), .half); XCTAssertEqual(Level.from(percent: 35), .half)
        XCTAssertEqual(Level.from(percent: 34), .low); XCTAssertEqual(Level.from(percent: 1), .low)
        XCTAssertEqual(Level.from(percent: 0), .empty)
        XCTAssertEqual(Level.allCases.map(\.bars), [4, 2, 1, 0])
    }

    func testSpoolsInTheBoxComeFirstAndEmptyOnesLast() {
        let d = ShopData(spools: [
            Spool(id: "shelf", material: "PETG", colourName: "Red", place: .shelf, now: t0),
            Spool(id: "empty", material: "PLA", colourName: "Blue", level: .empty, place: .box1, now: t0),
            Spool(id: "b3", material: "PLA", colourName: "White", place: .box3, now: t0),
            Spool(id: "b2", material: "PLA", colourName: "Green", place: .box2, now: t0),
        ])
        XCTAssertEqual(d.liveSpools.map(\.id), ["b2", "b3", "shelf", "empty"])
        XCTAssertEqual(d.liveSpools[0].title, "PLA Green")
    }

    func testDraggingGivesEveryThingItsPlace() {
        var d = ShopData(things: [Thing(id: "a", name: "A", order: 1, now: t0), Thing(id: "b", name: "B", order: 2, now: t0), Thing(id: "c", name: "C", order: 3, now: t0)])
        let changed = d.reordered(["c", "a", "b"])
        XCTAssertEqual(changed.count, 3)
        for t in changed { d.things[d.things.firstIndex { $0.id == t.id }!] = t }
        XCTAssertEqual(d.liveThings.map(\.id), ["c", "a", "b"])
        XCTAssertTrue(d.reordered(["c", "a", "b"]).isEmpty, "nothing moved, nothing saved")
        XCTAssertEqual(d.nextOrder, 4)
    }

    func testNamesTypedOnceAreOfferedMostUsedFirst() {
        let d = ShopData(things: [Thing(id: "a", name: "A", forWhom: "Kim", now: t0), Thing(id: "b", name: "B", forWhom: "Desk", now: t0)],
                         prints: [PrintRecord(id: "p", name: "P", forWhom: "Kim ", now: t0), PrintRecord(id: "q", name: "Q", forWhom: "", now: t0)])
        XCTAssertEqual(d.people, ["Kim", "Desk"])
    }

    func testAPrintIsFoundByItsWordsItsSpoolItsPersonAndWhatWentWrong() {
        let d = ShopData(spools: [Spool(id: "s1", material: "PETG", colourName: "Orange", now: t0)], prints: [
            PrintRecord(id: "a", name: "Hose hook", day: "2026-07-01", forWhom: "Kim", spoolID: "s1", spoolText: "PETG Orange", now: t0),
            PrintRecord(id: "b", name: "Café sign", day: "2026-07-02", forWhom: "Desk", spoolText: "PLA Yellow", wrongFirst: "Warped at the corners", now: t0),
            PrintRecord(id: "c", name: "Clip", day: "2026-07-03", spoolText: "PLA Yellow", worked: false, now: t0),
        ])
        func ids(_ s: PrintSearch) -> [String] { d.prints(matching: s).map(\.id) }
        XCTAssertEqual(ids(PrintSearch()), ["c", "b", "a"], "nothing asked: everything, newest first")
        XCTAssertEqual(ids(PrintSearch(text: "hook")), ["a"])
        XCTAssertEqual(ids(PrintSearch(text: "  CAFE  ")), ["b"], "capitals and accents do not matter")
        XCTAssertEqual(ids(PrintSearch(text: "pla yellow")), ["c", "b"], "the material")
        XCTAssertEqual(ids(PrintSearch(text: "yellow warped")), ["b"], "every word must be found")
        XCTAssertEqual(ids(PrintSearch(text: "kim")), ["a"])
        XCTAssertEqual(ids(PrintSearch(spool: "PETG Orange")), ["a"])
        XCTAssertEqual(ids(PrintSearch(whom: "Desk")), ["b"])
        XCTAssertEqual(ids(PrintSearch(wentWrong: true)), ["c", "b"])
        XCTAssertEqual(ids(PrintSearch(text: "clip", spool: "PETG Orange")), [])
        XCTAssertEqual(d.printSpools, ["PETG Orange", "PLA Yellow"]); XCTAssertEqual(d.printPeople, ["Desk", "Kim"])
        XCTAssertFalse(PrintSearch(text: "   ").isOn)
    }

    func testAStartedThingKnowsWhenItShouldBeFinished() throws {
        var t = Thing(id: "a", name: "A", printSeconds: 3600, now: t0)
        XCTAssertNil(t.doneAt); XCTAssertFalse(t.isPrinting)
        t.startedAt = t0
        XCTAssertEqual(t.doneAt, t0.addingTimeInterval(3600)); XCTAssertTrue(t.isPrinting)
        let back = try JSONDecoder.app.decode(Thing.self, from: JSONEncoder.app.encode(t))
        XCTAssertEqual(back.startedAt, t0); XCTAssertEqual(back.printSeconds, 3600)
        t.printSeconds = nil
        XCTAssertNil(t.doneAt, "no time known: no moment")
        let old = try JSONDecoder.app.decode(Thing.self, from: Data(#"{"id":"x","name":"Old"}"#.utf8))
        XCTAssertNil(old.startedAt); XCTAssertNil(old.printSeconds)
    }

    func testAPrintFileFromSnugGridFitComesOntoTheWaitingListOnce() throws {
        let raw = Data(#"{"kind":"snug-print-file","name":"Battery bin","count":2,"fileName":"2x Battery bin (1x2, gap 0.5).3mf","seconds":3900,"grams":38,"at":"2026-07-01T10:00:00.000Z"}"#.utf8)
        let now = t0
        let n = try XCTUnwrap(FromSnug.read(raw, key: "20260701-100000-ab12", now: now))
        XCTAssertEqual(n.count, 2); XCTAssertEqual(n.seconds, 3900)
        let d = ShopData(things: [Thing(id: "a", name: "A", order: 4, now: t0)])
        let (one, added) = d.takingIn([n])
        XCTAssertEqual(added.count, 1)
        let t = try XCTUnwrap(one.liveThings.last)
        XCTAssertEqual(t.name, "2x Battery bin"); XCTAssertEqual(t.sourceValue, .fusion); XCTAssertEqual(t.order, 5)
        XCTAssertEqual(t.printSeconds, 3900); XCTAssertEqual(t.note, "From Snug GridFit. About 38 g in all.")
        XCTAssertEqual(t.id, "thing-snug-20260701-100000-ab12")
        XCTAssertTrue(one.takingIn([n]).added.isEmpty, "the same small file twice is once")
        var other = n; other.key = "another"
        XCTAssertTrue(one.takingIn([other]).added.isEmpty, "the same thing is already waiting")
        var removed = one
        removed.things[removed.things.count - 1].meta.deletedAt = now
        XCTAssertTrue(removed.takingIn([n]).added.isEmpty, "removed in the app stays removed")
        XCTAssertEqual(removed.takingIn([other]).added.count, 1, "a new print file of it waits again")
        XCTAssertNil(FromSnug.read(Data(#"{"spools":[]}"#.utf8), key: "x"))
        XCTAssertNil(FromSnug.read(Data(#"{"kind":"snug-print-file","name":"  "}"#.utf8), key: "x"))
        XCTAssertNil(FromSnug.read(Data("nope".utf8), key: "x"))
    }

    func testWordsForFigures() {
        XCTAssertEqual(Words.time(seconds: 5400), "1 h 30 min"); XCTAssertEqual(Words.time(seconds: 2700), "45 min")
        XCTAssertEqual(Words.time(seconds: 7200), "2 h"); XCTAssertEqual(Words.time(seconds: 20), "0 min")
        XCTAssertEqual(Words.grams(45.12), "45 g"); XCTAssertEqual(Words.grams(4.5), "4.5 g"); XCTAssertEqual(Words.grams(132), "132 g")
        XCTAssertEqual(Words.layer(0.2), "0.20 mm")
    }

    func testOnlyWebAddressesAreLinks() {
        XCTAssertEqual(Link.url("printables.com/model/1")?.absoluteString, "https://printables.com/model/1")
        XCTAssertEqual(Link.url("http://example.com/a")?.scheme, "http")
        XCTAssertNil(Link.url("just words")); XCTAssertNil(Link.url("")); XCTAssertNil(Link.url("file:///etc/passwd")); XCTAssertNil(Link.url("javascript:alert(1)"))
    }

    func testAColourValueReadsAsAWord() {
        XCTAssertEqual(ColourName.nearest("F4EE2A"), "Yellow"); XCTAssertEqual(ColourName.nearest("FFFFFF"), "White")
        XCTAssertEqual(ColourName.nearest("0056B8"), "Blue"); XCTAssertEqual(ColourName.nearest("042F56"), "Dark blue")
        XCTAssertEqual(PrintFile.hex("#F4EE2AFF"), "F4EE2A"); XCTAssertEqual(PrintFile.hex("nope"), "")
    }

    // MARK: Print files

    private let settings = """
    {"layer_height":"0.2","enable_support":"1","support_type":"tree(auto)","print_settings_id":"0.20mm Standard @Test","filament_type":["PETG"],"filament_colour":["#F58220"]}
    """
    private let sliced = """
    <?xml version="1.0" encoding="UTF-8"?><config><header><header_item key="X-BBL-Client-Type" value="slicer"/></header>
    <plate><metadata key="index" value="1"/><metadata key="prediction" value="5400"/><metadata key="weight" value="45.12"/><metadata key="support_used" value="false"/>
    <filament id="1" type="PLA" color="#1FA046" used_m="15.1" used_g="45.12"/></plate>
    <plate><metadata key="index" value="2"/><metadata key="prediction" value="600"/><metadata key="weight" value="3.5"/><metadata key="support_used" value="true"/></plate></config>
    """
    private let header = """
    <?xml version="1.0" encoding="UTF-8"?><config><header><header_item key="X-BBL-Client-Type" value="slicer"/></header></config>
    """
    private let model = #"<?xml version="1.0"?><model><metadata name="Title">Hook &amp; plate</metadata></model>"#

    func testASlicedFileGivesTimeGramsAndTheRest() throws {
        let png = Data([0x89, 0x50, 0x4E, 0x47, 1, 2, 3])
        let zip = TestZip.make([("Metadata/project_settings.config", Data(settings.utf8), true), ("Metadata/slice_info.config", Data(sliced.utf8), true),
                                ("Metadata/plate_1.png", png, false), ("3D/3dmodel.model", Data(model.utf8), true)])
        let f = try PrintFile.read(zip, fileName: "Some_file.gcode.3mf")
        XCTAssertEqual(f.name, "Hook & plate")
        XCTAssertEqual(f.layerHeight, 0.2); XCTAssertEqual(f.supports, .tree); XCTAssertEqual(f.profile, "0.20mm Standard @Test")
        XCTAssertEqual(f.material, "PETG"); XCTAssertEqual(f.colourHex, "F58220")
        XCTAssertTrue(f.isSliced); XCTAssertEqual(f.plates.count, 2)
        XCTAssertEqual(f.plates[0].seconds, 5400); XCTAssertEqual(f.plates[0].grams, 45.12)
        XCTAssertEqual(f.supports(plate: f.plates[0]), Supports.none, "this plate was printed without supports")
        XCTAssertEqual(f.supports(plate: f.plates[1]), .tree)
        XCTAssertEqual(PrintFile.picture(zip, file: f, plate: 1), png)
        XCTAssertEqual(PrintFile.picture(zip, file: f, plate: 2), png, "a plate without a picture shows plate 1")
    }

    func testAProjectSavedWithoutSlicingHasNoTimeAndGrams() throws {
        let zip = TestZip.make([("Metadata/project_settings.config", Data(#"{"layer_height":"0.16","enable_support":"0","filament_type":["PLA"]}"#.utf8), false),
                                ("Metadata/slice_info.config", Data(header.utf8), true)])
        let f = try PrintFile.read(zip, fileName: "Wall_Hook+v2.3mf")
        XCTAssertEqual(f.name, "Wall Hook v2")
        XCTAssertFalse(f.isSliced); XCTAssertTrue(f.plates.isEmpty)
        XCTAssertEqual(f.layerHeight, 0.16); XCTAssertEqual(f.supports, Supports.none); XCTAssertEqual(f.material, "PLA")
        XCTAssertNil(PrintFile.picture(zip, file: f, plate: nil))
    }

    func testWhatIsNoPrintFileIsRefused() {
        XCTAssertThrowsError(try PrintFile.read(Data("hello, not a zip at all".utf8), fileName: "a.3mf"))
        XCTAssertThrowsError(try PrintFile.read(Data(), fileName: "a.3mf"))
        XCTAssertThrowsError(try PrintFile.read(TestZip.make([("readme.txt", Data("x".utf8), false)]), fileName: "a.3mf"))
        // Cut off in the middle (a download that did not finish).
        let whole = TestZip.make([("Metadata/project_settings.config", Data(settings.utf8), true)])
        XCTAssertThrowsError(try PrintFile.read(whole.prefix(whole.count / 2), fileName: "a.3mf"))
        // Settings that are not what they should be: read as far as it goes, nothing invented.
        let odd = TestZip.make([("Metadata/project_settings.config", Data(#"{"layer_height":"thick","enable_support":7}"#.utf8), false)])
        let f = try? PrintFile.read(odd, fileName: "odd.3mf")
        XCTAssertNotNil(f); XCTAssertNil(f?.layerHeight); XCTAssertNil(f?.supports)
    }

    /// One of the owner's own files, when a path is given (never in the repository): PRINT_FILE=/path swift test
    func testARealFileWhenGiven() throws {
        guard let path = ProcessInfo.processInfo.environment["PRINT_FILE"] else { throw XCTSkip("no file given") }
        let data = try Data(contentsOf: URL(fileURLWithPath: path), options: .mappedIfSafe)
        let f = try PrintFile.read(data, fileName: (path as NSString).lastPathComponent)
        print("REAL FILE:", f.name, "| layer", f.layerHeight as Any, "| supports", f.supports as Any, "| profile", f.profile, "| material", f.material, f.colourHex,
              "| plates", f.plates, "| picture bytes", PrintFile.picture(data, file: f, plate: nil)?.count as Any)
        XCTAssertNotNil(f.layerHeight)
    }
}

extension RulesTests {
    /// The owner's own "Bring in" file, when a path is given (never in the repository): BRING_IN=/path swift test
    func testARealBringInFileWhenGiven() throws {
        guard let path = ProcessInfo.processInfo.environment["BRING_IN"] else { throw XCTSkip("no file given") }
        let out = try BringIn.read(try Data(contentsOf: URL(fileURLWithPath: path)))
        print("BRING IN:", out.line, out.data.liveSpools.map { "\($0.title) \($0.levelValue.title)" }, out.data.livePrints.map { "\($0.name) \(Words.time(seconds: $0.seconds ?? 0))" })
    }
}

/// Builds a small zip in memory (stored or deflated entries), so no file from a real printer lives in the repository.
enum TestZip {
    static func make(_ files: [(name: String, data: Data, deflate: Bool)]) -> Data {
        var out = Data(), dir = Data()
        func le16(_ v: Int) -> Data { Data([UInt8(v & 255), UInt8(v >> 8 & 255)]) }
        func le32(_ v: Int) -> Data { Data([UInt8(v & 255), UInt8(v >> 8 & 255), UInt8(v >> 16 & 255), UInt8(v >> 24 & 255)]) }
        for f in files {
            var body = f.data, method = 0
            if f.deflate {
                var buffer = Data(count: f.data.count + 256)
                let n = buffer.withUnsafeMutableBytes { dst in f.data.withUnsafeBytes { src in
                    compression_encode_buffer(dst.bindMemory(to: UInt8.self).baseAddress!, f.data.count + 256, src.bindMemory(to: UInt8.self).baseAddress!, f.data.count, nil, COMPRESSION_ZLIB) } }
                if n > 0 { body = buffer.prefix(n); method = 8 }
            }
            let name = Data(f.name.utf8), offset = out.count
            var common = Data()
            common.append(le16(method)); common.append(le16(0)); common.append(le16(0)); common.append(le32(0))
            common.append(le32(body.count)); common.append(le32(f.data.count)); common.append(le16(name.count)); common.append(le16(0))
            out.append(le32(0x0403_4b50)); out.append(le16(20)); out.append(le16(0)); out.append(common); out.append(name); out.append(body)
            dir.append(le32(0x0201_4b50)); dir.append(le16(20)); dir.append(le16(20)); dir.append(le16(0)); dir.append(common)
            dir.append(le16(0)); dir.append(le16(0)); dir.append(le16(0)); dir.append(le32(0)); dir.append(le32(offset)); dir.append(name)
        }
        let dirOffset = out.count
        out.append(dir)
        out.append(le32(0x0605_4b50)); out.append(le16(0)); out.append(le16(0)); out.append(le16(files.count)); out.append(le16(files.count))
        out.append(le32(dir.count)); out.append(le32(dirOffset)); out.append(le16(0))
        return out
    }
}
