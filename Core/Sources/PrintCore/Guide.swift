import Foundation

// "How it works" as data, so a test can check it (one short sentence per line, 2–5 lines a part).
// The screens only draw it. The truth is the code: a line describes only what is on a screen in this version.
// 0.1 has words and signs only; pictures of the real screens follow (they are paused for every app until 31 Dec 2026).

public enum Guide {
    public static let appVersion = "0.2.2"

    /// One mark or colour with its meaning in a few plain words.
    public struct Sign: Sendable, Equatable, Identifiable {
        public let id: String
        public let symbol: String
        public let hex: String
        public let name: String
        public let meaning: String
        public init(id: String, symbol: String, hex: String, name: String, meaning: String) {
            self.id = id; self.symbol = symbol; self.hex = hex; self.name = name; self.meaning = meaning
        }
    }

    public struct Part: Sendable, Equatable, Identifiable {
        public let id: String
        public let title: String
        /// An SF Symbol.
        public let symbol: String
        public let hex: String
        public let lines: [String]
    }

    /// The colours of the parts (day). The app's Theme uses the same values.
    public enum Hex {
        public static let waiting = "E07A10"
        public static let spools = "7C3AED"
        public static let printed = "1F9D55"
        public static let worked = "2563EB"
        public static let wrong = "C99700"
        public static let who = "D6336C"
        public static let settings = "BF2E9C"
        public static let storage = "5B6B7F"
        public static let alarm = "D92D20"
    }

    public static let parts: [Part] = [
        Part(id: "home", title: "The first page", symbol: "house.fill", hex: Hex.printed, lines: [
            "Three parts: what is waiting, your spools, and what you have printed.",
            "Tap a part's heading to see all of it.",
            "On the iPad and the Mac the three parts stand side by side.",
        ]),
        Part(id: "waiting", title: "Waiting", symbol: "tray.full.fill", hex: Hex.waiting, lines: [
            "\"Add a thing\" takes a name; it can be just an idea.",
            "A thing can say for whom it is, where it comes from, and carry a link or a file's name.",
            "Hold a row and drag it to put the list in your own order.",
            "\"I printed it\" asks for the print file and moves the thing to Printed.",
        ]),
        Part(id: "printing", title: "Printing now", symbol: "timer", hex: Hex.waiting, lines: [
            "Open a waiting thing, pick how long the print takes, and tap \"I started the print\".",
            "A notice comes when the print should be finished.",
            "The list shows \"Printing\" and the time it should be done.",
            "\"Not printing any more\" stops the reminder; the thing keeps waiting.",
        ]),
        Part(id: "snug", title: "From Snug GridFit", symbol: "cube.fill", hex: Hex.waiting, lines: [
            "A print file saved in AMS Snug GridFit comes onto the waiting list by itself.",
            "It is marked Fusion and carries the file's name and a rough print time.",
            "The same bin is not added twice while it is still waiting.",
        ]),
        Part(id: "spools", title: "Spools", symbol: "circle.circle.fill", hex: Hex.spools, lines: [
            "A spool has a material, a colour, a brand and a shop.",
            "Tap Full, Half, Low or Empty to say how much is left.",
            "A spool is in the spool box, place 1 to 4, or on the shelf.",
            "The app never counts grams on a spool.",
        ]),
        Part(id: "printed", title: "Printed", symbol: "checkmark.seal.fill", hex: Hex.printed, lines: [
            "\"Add a print from its file\" reads the file you saved in Bambu Studio.",
            "The file gives the name, the layer height, the supports, the profile and a small picture.",
            "A sliced file (File, Export, Export plate sliced file) also gives the time and the grams.",
            "What the file does not say, you fill in yourself.",
            "Add your photo of the result from the camera or from Photos.",
        ]),
        Part(id: "finding", title: "Finding a print", symbol: "magnifyingglass", hex: Hex.printed, lines: [
            "On Printed, type a word: a name, a material, a person, or what went wrong.",
            "\"Spool\" and \"For whom\" show only the prints of one spool or one person.",
            "\"Went wrong\" shows the prints that failed or had a problem first.",
            "\"Show all\" brings every print back.",
        ]),
        Part(id: "worked", title: "What worked", symbol: "slider.horizontal.3", hex: Hex.worked, lines: [
            "Every print keeps its spool, layer height, supports, side down, time and grams.",
            "\"What went wrong first\" holds what failed before it worked.",
            "\"Print it again\" puts the thing back on the waiting list.",
        ]),
        Part(id: "storage", title: "iCloud and safety copies", symbol: "icloud.fill", hex: Hex.storage, lines: [
            "Everything is kept in iCloud and shows on your iPhone, iPad and Mac.",
            "It works without internet and catches up later.",
            "A photo taken on another device can take a moment to arrive.",
            "One safety copy is made each day; Settings can put one back.",
        ]),
    ]

    public static let signs: [Sign] = [
        Sign(id: "waiting", symbol: "tray.full.fill", hex: Hex.waiting, name: "Orange tray", meaning: "Waiting to be printed."),
        Sign(id: "spools", symbol: "circle.circle.fill", hex: Hex.spools, name: "Violet spool", meaning: "Your spools."),
        Sign(id: "printed", symbol: "checkmark.seal.fill", hex: Hex.printed, name: "Green seal", meaning: "Printed things."),
        Sign(id: "worked", symbol: "checkmark.circle.fill", hex: Hex.printed, name: "Green tick", meaning: "The print worked."),
        Sign(id: "failed", symbol: "xmark.circle.fill", hex: Hex.wrong, name: "Gold cross", meaning: "The print did not work."),
        Sign(id: "settings", symbol: "slider.horizontal.3", hex: Hex.worked, name: "Blue sliders", meaning: "The settings a print was made with."),
        Sign(id: "wrong", symbol: "exclamationmark.bubble.fill", hex: Hex.wrong, name: "Gold bubble", meaning: "What went wrong first."),
        Sign(id: "who", symbol: "person.fill", hex: Hex.who, name: "Pink person", meaning: "For whom the thing is."),
        Sign(id: "bars", symbol: "chart.bar.fill", hex: Hex.spools, name: "Four small bars", meaning: "How full a spool is: four Full, two Half, none Empty."),
        Sign(id: "low", symbol: "minus.rectangle.fill", hex: Hex.wrong, name: "One gold bar", meaning: "The spool is Low."),
        Sign(id: "drag", symbol: "line.3.horizontal", hex: Hex.waiting, name: "Three lines", meaning: "Hold the row and drag it to another place."),
        Sign(id: "printing", symbol: "timer", hex: Hex.waiting, name: "Orange timer", meaning: "The thing is printing now."),
        Sign(id: "reminder", symbol: "bell.fill", hex: Hex.waiting, name: "Orange bell", meaning: "The reminder when a print should be finished."),
        Sign(id: "noreminder", symbol: "bell.slash.fill", hex: Hex.waiting, name: "Bell with a line", meaning: "Stop the reminder."),
        Sign(id: "search", symbol: "magnifyingglass", hex: Hex.printed, name: "Green magnifier", meaning: "Search the prints."),
        Sign(id: "on", symbol: "rectangle.fill", hex: Hex.spools, name: "Full-colour button", meaning: "This choice is on; a pale one is off."),
        Sign(id: "link", symbol: "link", hex: Hex.worked, name: "Chain", meaning: "A web link to the model."),
        Sign(id: "file", symbol: "doc.fill", hex: Hex.worked, name: "Page", meaning: "The file of the model or the print."),
        Sign(id: "arriving", symbol: "icloud.and.arrow.down", hex: Hex.printed, name: "Cloud with arrow", meaning: "The photo is not on this device yet."),
        Sign(id: "cloud", symbol: "icloud.fill", hex: Hex.storage, name: "Grey-blue cloud", meaning: "iCloud and saving."),
        Sign(id: "alarm", symbol: "exclamationmark.triangle.fill", hex: Hex.alarm, name: "Red triangle", meaning: "Something could not be saved or read."),
    ]
}
