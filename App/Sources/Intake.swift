import SwiftUI
import UniformTypeIdentifiers
import PrintCore

/// A print being added or changed: what the page with Save works on.
struct PrintDraft: Identifiable {
    let id = UUID()
    var print: PrintRecord
    var isNew: Bool
    /// What the print file said (new prints only).
    var file: PrintFile?
    /// The file's bytes, kept while the page is open, for the other plates' pictures.
    var fileData: Data?
    var plate: Int?
    /// The thing on the waiting list this print was (it leaves the list when the print is saved).
    var thingID: String?
}

/// Taking a print file in: from "Add a print from its file", from a file dropped on the Mac window, or from
/// "Open with" in Files and the Finder. The file is read off the screen's thread; it is never changed.
@MainActor
final class Intake: ObservableObject {
    @Published var draft: PrintDraft?
    @Published var problem: String?
    @Published var picking = false
    @Published private(set) var reading = false
    /// The thing on the waiting list the next file belongs to.
    private var forThing: Thing?
    /// Which read is the current one: a read that was given up, or is late, changes nothing.
    private var turn = 0

    /// Every type the system knows for ".3mf" (Bambu Studio brings its own on the Mac), and a plain zip.
    static var fileTypes: [UTType] {
        var types = UTType.types(tag: "3mf", tagClass: .filenameExtension, conformingTo: nil)
        types.append(UTType(importedAs: "com.schabbauer.AMSPrintShop.3mf"))
        types.append(.zip)
        return types
    }

    func pick(for thing: Thing? = nil) {
        forThing = thing
        // Off and on again: a picker that could not open before must not block this one.
        picking = false
        DispatchQueue.main.async { self.picking = true }
    }
    /// The picker was closed without a file: the waiting thing it was for is forgotten.
    func pickCancelled() { forThing = nil }
    /// "Stop" under "Reading the file …": a file that iCloud never delivers must not block the app.
    func stopReading() { turn += 1; reading = false }

    /// A file arrived. `thing`: the waiting thing it belongs to (nil = the one "I printed it" was pressed on, if any).
    func take(_ url: URL, store: Store, fromPicker: Bool = false) {
        // Only a file from the picker belongs to the thing "I printed it" was pressed on.
        let thing = fromPicker ? forThing : nil
        forThing = nil
        guard !reading, draft == nil, store.sheetsOpen == 0 else { return }
        guard !store.refusesChanges() else { return }
        reading = true
        turn += 1
        let mine = turn
        let name = url.lastPathComponent
        // A queue of its own: a read that hangs must not hold up the app's other work.
        DispatchQueue.global(qos: .userInitiated).async {
            let result = Intake.read(url)
            Task { @MainActor in
                guard mine == self.turn else { return }
                self.reading = false
                switch result {
                case .failure(let why): self.problem = why.text(name)
                case .success(let (file, data)): self.open(file, data: data, thing: thing, store: store)
                }
            }
        }
    }

    enum Why: Error {
        case unreadable, empty, tooLarge, notAPrintFile
        func text(_ name: String) -> String {
            switch self {
            case .unreadable: "\"\(name)\" could not be opened. If it is in iCloud Drive, wait until it has downloaded and try again."
            case .empty: "\"\(name)\" is empty."
            case .tooLarge: "\"\(name)\" is too large to read (over 200 MB)."
            case .notAPrintFile: "\"\(name)\" is not a print file from Bambu Studio. Pick a file that ends in .3mf."
            }
        }
    }

    nonisolated private static func read(_ url: URL) -> Result<(PrintFile, Data), Why> {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        var data: Data?
        var tooLarge = false
        var problem: NSError?
        NSFileCoordinator().coordinate(readingItemAt: url, options: .withoutChanges, error: &problem) { u in
            let size = (try? u.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0
            guard size <= 200_000_000 else { tooLarge = true; return }
            // Read whole (not mapped): the file may be moved or removed while the page is still open.
            data = try? Data(contentsOf: u)
        }
        if tooLarge { return .failure(.tooLarge) }
        guard let data else { return .failure(.unreadable) }
        guard !data.isEmpty else { return .failure(.empty) }
        guard let file = try? PrintFile.read(data, fileName: url.lastPathComponent) else { return .failure(.notAPrintFile) }
        return .success((file, data))
    }

    private func open(_ file: PrintFile, data: Data, thing: Thing?, store: Store) {
        // A page with Save opened meanwhile ("Change"): it keeps what was typed; the file is not taken.
        guard draft == nil, store.sheetsOpen == 0 else { return }
        let plate = file.plates.first
        var p = PrintRecord(name: thing?.name ?? file.name)
        p.forWhom = thing?.forWhom ?? ""
        p.link = thing?.link ?? ""
        p.fileName = file.fileName
        p.layerHeight = file.layerHeight
        p.profile = file.profile
        p.spoolText = Intake.spoolWords(file, plate: plate)
        Intake.apply(plate, of: file, to: &p)
        if let png = PrintFile.picture(data, file: file, plate: plate?.index) { p.filePicture = store.photos.keepPicture(png) }
        draft = PrintDraft(print: p, isNew: true, file: file, fileData: data, plate: plate?.index, thingID: thing?.id)
    }

    /// "PLA Green": the material and the colour the file names.
    static func spoolWords(_ file: PrintFile, plate: PrintFile.Plate?) -> String {
        let material = plate?.material ?? file.material
        let hex = plate?.colourHex ?? file.colourHex
        return [material, ColourName.nearest(hex)].filter { !$0.isEmpty }.joined(separator: " ")
    }
    /// What one plate says: time, grams, supports.
    static func apply(_ plate: PrintFile.Plate?, of file: PrintFile, to p: inout PrintRecord) {
        p.seconds = plate?.seconds
        p.grams = plate?.grams
        p.supports = file.supports(plate: plate)?.rawValue
    }

    /// Changing a print that is already there.
    func edit(_ print: PrintRecord) { draft = PrintDraft(print: print, isNew: false) }

    /// A print without a file is not offered in this version; test runs open the page with invented values.
    func sample(store: Store) {
        var p = PrintRecord(name: "Battery bin 2x1")
        p.fileName = "Battery bin 2x1.gcode.3mf"; p.layerHeight = 0.2; p.profile = "0.20mm Standard"; p.spoolText = "PLA Green"
        p.seconds = 4380; p.grams = 38; p.supports = Supports.none.rawValue
        draft = PrintDraft(print: p, isNew: true)
    }
}

/// The file picker, the page with Save, the "could not be read" alert, dropping a file on the window and
/// "Open with" — on the root view, so they work from every page.
struct IntakeViews: ViewModifier {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var intake: Intake
    @EnvironmentObject private var nav: Nav
    func body(content: Content) -> some View {
        content
            .fileImporter(isPresented: $intake.picking, allowedContentTypes: Intake.fileTypes, allowsMultipleSelection: false) { result in
                if case .success(let urls) = result, let url = urls.first { intake.take(url, store: store, fromPicker: true) } else { intake.pickCancelled() }
            } onCancellation: { intake.pickCancelled() }
            .sheet(item: $intake.draft) { draft in
                PrintSheet(draft: draft) { saved in nav.path = [.printed, .print(saved.id)] }
            }
            .alert("The file was not added", isPresented: Binding(get: { intake.problem != nil }, set: { if !$0 { intake.problem = nil } })) {
                Button("OK", role: .cancel) {}
            } message: { Text(intake.problem ?? "") }
            .onOpenURL { url in if url.isFileURL { intake.take(url, store: store) } }
            .dropDestination(for: URL.self) { urls, _ in
                guard let url = urls.first(where: { $0.isFileURL && $0.pathExtension.lowercased() == "3mf" }), intake.draft == nil else { return false }
                intake.take(url, store: store)
                return true
            }
            .overlay {
                if intake.reading {
                    VStack(spacing: 10) {
                        ProgressView("Reading the file …")
                        Button("Stop") { intake.stopReading() }.buttonStyle(.bordered).accessibilityIdentifier("intake-stop")
                    }
                    .padding(16)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
                        .accessibilityIdentifier("intake-reading")
                }
            }
    }
}
