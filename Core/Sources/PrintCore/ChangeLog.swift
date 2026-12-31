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
        ChangeEntry(version: "0.2.2", date: "31 Dec 2026", new: [], changed: [], fixed: [
            "Every field to type in now stands in a box you can see, on iPhone, iPad and Mac, by day and by night: a print, a spool, a waiting thing, \"For whom\" and the search on Printed. Before: on the Mac the fields had no frame at all, so it was hard to see where to type.",
            "Typing starts at the left edge of the box. Before: the words stood at the right edge of the row.",
            "Some example words in empty fields are shorter and say what to enter, for example \"e.g. the flat back\" for Side down and \"e.g. PLA\" for Material.",
        ]),
        ChangeEntry(version: "0.2.1", date: "26 Dec 2026", new: [], changed: [], fixed: [
            "Print-done reminder: a notice that came while the app was open could stop the app. Now it cannot.",
            "Print-done reminder: the app could stand still for a moment while the device was slow to take a notice away. Now the screen never waits for that.",
            "Print-done reminder: when a print's time or name changed, its notice was taken away and then set again, so it could get lost in between. Now it is replaced in one go.",
            "Print-done reminder: if the device does not take a notice, that thing says so, on its page and in the list. Before: the page still promised that a notice comes.",
        ]),
        ChangeEntry(version: "0.2", date: "26 Dec 2026", new: [
            "Print-done reminder. Open a thing on the waiting list, pick how long the print takes (hours and minutes), and tap \"I started the print — remind me\". A notice comes when the print should be finished: take a photo and note how it went.",
            "The first time, the iPhone, iPad or Mac asks whether Print Shop may send notices. If you say no, the page says so and the time still shows in the list.",
            "A thing that is printing shows an orange timer and \"Printing · done about 14:35\" on the first page and on Waiting. After that time it reads \"Should be finished since 14:35\".",
            "\"Not printing any more — stop the reminder\" takes the notice away; the thing keeps waiting, and its time is kept for the next try.",
            "A print started on one device is reminded on your other devices too, once the app has been open there and notices are allowed there. The card offers \"Allow notices on this device\" where that has not been asked yet. A print you stop on one device can still ring on another until the app has been open there.",
            "Search on Printed. Type a word and only the prints with that word stay: the name, the material and colour of the spool, for whom, what went wrong first, the side down, the profile or the file name. Capitals and accents do not matter; with two words, both must be found.",
            "Three quick picks under the search field: \"Spool\" (one spool's prints), \"For whom\" (one person's prints) and \"Went wrong\" (prints that did not work or that say what went wrong first). A pick that is on is in full colour.",
            "While you search, a line says how many prints match, for example \"2 of 8 prints\", and \"Show all\" brings every print back.",
            "From Snug GridFit. A print file you save in AMS Snug GridFit (version 0.19) comes onto the waiting list by itself, at the end: marked Fusion, with the file's name, and for a bin with a rough print time that is already picked when you start the print.",
            "A card on the first page says what came in from Snug GridFit, until you close it.",
            "The same bin is not added twice while it is still waiting. A thing you removed stays removed; a new print file of it waits again.",
            "Signs in this app has five new rows: the orange timer, the orange bell, the bell with a line (stop the reminder), the green magnifier, and the full-colour button for a choice that is on.",
            "How it works has three new parts: Printing now, From Snug GridFit, and Finding a print.",
        ], changed: [
            "Your data file has a new form, because a thing now keeps its print time and when it was started. Before: a device still on 0.1 could change everything. Now: once 0.2 has saved, a device on 0.1 shows \"A newer version of the app saved your data\" and changes nothing until it is updated.",
            "A page of a waiting thing has a new card \"Printing now\" above \"I printed it\".",
        ], fixed: []),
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
