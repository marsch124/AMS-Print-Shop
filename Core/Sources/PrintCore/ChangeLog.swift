import Foundation

// "What's new": every version, newest first. All words are plain English.

public struct ChangeEntry: Sendable, Equatable, Identifiable {
    public let version: String
    public let date: String
    public let new: [String]
    public let changed: [String]
    public let fixed: [String]
    public var id: String { version }
}

public enum ChangeLog {
    public static let entries: [ChangeEntry] = [
        ChangeEntry(version: "0.1", date: "26 Dec 2026", new: [
            "The first version. AMS Print Shop keeps your 3D printing in one place: what is waiting, your spools, and what you have printed, on iPhone, iPad and Mac.",
            "The first page shows the three parts together. On the iPad and the Mac they stand side by side.",
            "Waiting: add a thing with a name; it can be just an idea. Say for whom it is, where it comes from (Fusion, Download, 3D Builds, Idea), and give it a link or pick its file on the Mac.",
            "Waiting: hold a row and drag it to put the list in your own order.",
            "Waiting: \"I printed it\" asks for the print file and moves the thing to Printed.",
            "Spools: material, colour, brand, shop, and where the spool is (spool box place 1 to 4, or the shelf).",
            "Spools: one tap says how full a spool is: Full, Half, Low or Empty. The app never counts grams on a spool.",
            "Printed: \"Add a print from its file\" reads the file you saved in Bambu Studio. It fills in the name, the layer height, the supports, the profile, the material and a small picture.",
            "Printed: a sliced file (in Bambu Studio: File › Export › Export plate sliced file) also gives the time and the grams. With more than one plate you pick the plate.",
            "Printed: what the file does not say, you fill in yourself: which side was down, and what went wrong first.",
            "Printed: add your photo of the result, from the camera on iPhone and iPad or from Photos.",
            "A print page shows the photo, what worked, and what went wrong first. \"Print it again\" puts it back on the waiting list.",
            "On the Mac you can also drop a print file on the window.",
            "Your data is kept in iCloud and shows on all your devices. It works without internet and catches up later.",
            "Safety copies: one a day, and Settings can put one back.",
            "Settings has How it works, with Signs in this app, and What's new.",
        ], changed: [], fixed: []),
    ]

    public static var newest: ChangeEntry { entries[0] }
}
