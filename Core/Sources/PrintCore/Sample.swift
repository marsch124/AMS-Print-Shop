import Foundation

// Invented examples for pictures and screen tests (`-demo`). Nothing here is real.

public extension ShopData {
    /// The names of the sample pictures: the app draws them itself in a test run.
    static let samplePictures: [String: (symbol: String, hex: String)] = [
        "sample-hook.jpg": ("tshirt.fill", "E07A10"), "sample-clip.jpg": ("paperclip", "2563EB"), "sample-box.jpg": ("shippingbox.fill", "7C3AED"),
        "sample-stand.jpg": ("iphone", "1F9D55"), "sample-knob.jpg": ("dial.low.fill", "BF2E9C"),
    ]

    static func sample(now: Date = Date(), calendar: Calendar = .current) -> ShopData {
        func day(_ back: Int) -> String { Day.text(calendar.date(byAdding: .day, value: -back, to: now) ?? now, calendar: calendar) }
        let t = now.toMillisecond
        let green = Spool(id: "spool-green", material: "PLA", line: "PLA Basic", colourName: "Green", colourHex: "1FA046", level: .full, brand: "Northwind", shop: "Print Corner", place: .box1, now: t)
        let white = Spool(id: "spool-white", material: "PLA", line: "PLA Matte", colourName: "White", colourHex: "FFFFFF", level: .half, brand: "Northwind", shop: "Print Corner", place: .box2, now: t)
        let orange = Spool(id: "spool-orange", material: "PETG", line: "", colourName: "Orange", colourHex: "F58220", level: .low, brand: "Fjord", shop: "Maker Market", place: .box3, now: t)
        let black = Spool(id: "spool-black", material: "TPU", line: "", colourName: "Black", colourHex: "161616", level: .half, brand: "Fjord", shop: "", place: .shelf, now: t)
        let blue = Spool(id: "spool-blue", material: "PLA", line: "PLA Basic", colourName: "Blue", colourHex: "0056B8", level: .empty, brand: "Northwind", shop: "Print Corner", place: .shelf, now: t)
        let things = [
            Thing(id: "thing-1", name: "Phone stand, folding", forWhom: "Kim", source: .builds, link: "example.com/stand", order: 1, now: t),
            Thing(id: "thing-2", name: "Drawer bin for batteries", forWhom: "Workshop", source: .fusion, fileName: "Battery bin 2x1.3mf", order: 2,
                  printSeconds: 4380, startedAt: t.addingTimeInterval(-1800), now: t),
            Thing(id: "thing-3", name: "Cable clips, set of seven", forWhom: "Desk", source: .download, link: "example.com/clips", order: 3, now: t),
            Thing(id: "thing-4", name: "A hook for the garden hose", forWhom: "", source: .idea, order: 4, now: t),
        ]
        let prints = [
            PrintRecord(id: "print-1", name: "Wall hook for coats", day: day(3), forWhom: "Kim", spoolID: green.id, spoolText: green.title, layerHeight: 0.2,
                        supports: Supports.none, sideDown: "Flat back", profile: "0.20mm Standard", seconds: 5400, grams: 45, worked: true,
                        wrongFirst: "First try lifted at one corner. A brim fixed it.", fileName: "Wall hook.gcode.3mf", photo: "sample-hook.jpg", now: t),
            PrintRecord(id: "print-2", name: "Cable clip", day: day(9), forWhom: "Desk", spoolID: white.id, spoolText: white.title, layerHeight: 0.16,
                        supports: Supports.none, sideDown: "", profile: "0.16mm Optimal", seconds: 1260, grams: 6.5, worked: true, link: "example.com/clips",
                        fileName: "Cable clip.3mf", photo: "sample-clip.jpg", now: t),
            PrintRecord(id: "print-3", name: "Storage box with lid", day: day(21), forWhom: "Workshop", spoolID: orange.id, spoolText: orange.title, layerHeight: 0.2,
                        supports: .tree, sideDown: "Open side up", profile: "0.20mm Strength", seconds: 14_700, grams: 132, worked: true, photo: "sample-box.jpg", now: t),
            PrintRecord(id: "print-4", name: "Tablet stand", day: day(40), forWhom: "Kim", spoolID: nil, spoolText: "PLA Grey", layerHeight: 0.28,
                        supports: .normal, sideDown: "On its side", profile: "0.28mm Extra Draft", seconds: 9000, grams: 88, worked: false,
                        wrongFirst: "Too thin at the hinge: it broke. Print it with four walls.", filePicture: "sample-stand.jpg", now: t),
            PrintRecord(id: "print-5", name: "Knob for the cooker", day: day(62), forWhom: "", spoolID: black.id, spoolText: black.title, now: t),
        ]
        return ShopData(spools: [green, white, orange, black, blue], things: things, prints: prints)
    }
}
