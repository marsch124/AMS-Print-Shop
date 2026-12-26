import SwiftUI
import PhotosUI
import PrintCore

/// A print, new from its file or being changed. Cancel and Save.
/// What the file said is already filled in; everything can be changed; what the file did not say is typed here.
struct PrintSheet: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme

    private let draft: PrintDraft
    private let onSaved: (PrintRecord) -> Void
    @State private var p: PrintRecord
    @State private var day: Date
    @State private var layer: String
    @State private var hours: String
    @State private var minutes: String
    @State private var grams: String
    @State private var plate: Int?
    /// Photo and picture files made while this page is open: removed again when it is cancelled.
    @State private var made: [String] = []
    @State private var picked: PhotosPickerItem?
    @State private var camera = false
    @State private var photoProblem = false
    @State private var closed = false
    private let startDay: Date

    init(draft: PrintDraft, onSaved: @escaping (PrintRecord) -> Void) {
        self.draft = draft
        self.onSaved = onSaved
        let p = draft.print
        _p = State(initialValue: p)
        startDay = Day.date(p.day) ?? Date()
        _day = State(initialValue: startDay)
        _layer = State(initialValue: p.layerHeight.map { String(format: "%.2f", $0) } ?? "")
        _hours = State(initialValue: p.seconds.map { $0 / 3600 }.flatMap { $0 > 0 ? String($0) : nil } ?? "")
        _minutes = State(initialValue: p.seconds.map { String(Int((Double($0 % 3600) / 60).rounded())) } ?? "")
        _grams = State(initialValue: p.grams.map { $0 == $0.rounded() ? String(Int($0)) : String(format: "%.1f", $0) } ?? "")
        _plate = State(initialValue: draft.plate)
        _made = State(initialValue: draft.isNew ? [p.filePicture].compactMap { $0 } : [])
    }

    private var nameOK: Bool { !p.name.trimmingCharacters(in: .whitespaces).isEmpty }
    private var spools: [Spool] {
        // Spools of the file's material first; nothing is picked for him.
        let material = (draft.file?.material ?? "").lowercased()
        return store.data.liveSpools.sorted { a, b in (a.material.lowercased() == material ? 0 : 1) < (b.material.lowercased() == material ? 0 : 1) }
    }

    var body: some View {
        NavigationStack {
            Page {
                if let file = draft.file { fromFile(file) }
                photoCard
                Card {
                    VStack(alignment: .leading, spacing: Theme.gap) {
                        FieldRow(symbol: "textformat", colour: Theme.printed, title: "Name") {
                            TextField("What it is", text: $p.name).multilineTextAlignment(.trailing).textFieldStyle(.plain)
                                .accessibilityIdentifier("print-name")
                        }
                        Divider()
                        FieldRow(symbol: "calendar", colour: Theme.printed, title: "Printed on") {
                            DatePicker("Printed on", selection: $day, in: ...Date(), displayedComponents: .date).labelsHidden()
                                .accessibilityIdentifier("print-day")
                        }
                        Divider()
                        WhomPicker(name: $p.forWhom, people: store.data.people, idPrefix: "print")
                    }
                }
                HStack(spacing: Theme.gap) {
                    ChoiceButton(title: "It worked", symbol: "checkmark.circle.fill", chosen: p.worked, colour: Theme.printed, id: "print-worked") { p.worked = true }
                    ChoiceButton(title: "Did not work", symbol: "xmark.circle.fill", chosen: !p.worked, colour: Theme.wrong, id: "print-failed") { p.worked = false }
                }
                Card(wash: Theme.worked) {
                    VStack(alignment: .leading, spacing: Theme.gap) {
                        Label("What worked", systemImage: "slider.horizontal.3").font(.headline).foregroundStyle(Theme.ink(Theme.worked, scheme))
                        FieldRow(symbol: "circle.circle.fill", colour: Theme.spools, title: "Spool") {
                            Picker("Spool", selection: $p.spoolID) {
                                Text(p.spoolText.isEmpty ? "Not picked" : (draft.isNew ? "\(p.spoolText) (from the file)" : p.spoolText)).tag(String?.none)
                                ForEach(spools) { s in Text(spoolLine(s)).tag(String?.some(s.id)) }
                            }
                            .labelsHidden().accessibilityIdentifier("print-spool")
                        }
                        FieldRow(symbol: "square.stack.3d.up.fill", colour: Theme.worked, title: "Layer") {
                            TextField("0.20", text: $layer).multilineTextAlignment(.trailing).textFieldStyle(.plain).numberPad(decimal: true)
                                .frame(maxWidth: 80).accessibilityIdentifier("print-layer")
                            Text("mm").foregroundStyle(.secondary)
                        }
                        VStack(alignment: .leading, spacing: 4) {
                            FieldRow(symbol: "building.columns.fill", colour: Theme.settings, title: "Supports") { EmptyView() }
                            HStack(spacing: Theme.gap) {
                                ForEach(Supports.allCases) { s in
                                    ChoiceButton(title: s.title, symbol: nil, chosen: p.supportsValue == s, colour: Theme.settings, id: "print-supports-\(s.rawValue)") {
                                        p.supports = p.supportsValue == s ? nil : s.rawValue
                                    }
                                }
                            }
                        }
                        FieldRow(symbol: "arrow.down.to.line", colour: Theme.waiting, title: "Side down") {
                            TextField("Which side lay on the plate", text: $p.sideDown).multilineTextAlignment(.trailing).textFieldStyle(.plain)
                                .accessibilityIdentifier("print-side")
                        }
                        FieldRow(symbol: "doc.text.fill", colour: Theme.worked, title: "Profile") {
                            TextField("The profile's name", text: $p.profile).multilineTextAlignment(.trailing).textFieldStyle(.plain)
                                .accessibilityIdentifier("print-profile")
                        }
                        FieldRow(symbol: "clock.fill", colour: Theme.printed, title: "Time") {
                            TextField("0", text: $hours).multilineTextAlignment(.trailing).textFieldStyle(.plain).numberPad().frame(maxWidth: 44)
                                .accessibilityIdentifier("print-hours")
                            Text("h").foregroundStyle(.secondary)
                            TextField("0", text: $minutes).multilineTextAlignment(.trailing).textFieldStyle(.plain).numberPad().frame(maxWidth: 44)
                                .accessibilityIdentifier("print-minutes")
                            Text("min").foregroundStyle(.secondary)
                        }
                        FieldRow(symbol: "scalemass.fill", colour: Theme.printed, title: "Used") {
                            TextField("0", text: $grams).multilineTextAlignment(.trailing).textFieldStyle(.plain).numberPad(decimal: true)
                                .frame(maxWidth: 80).accessibilityIdentifier("print-grams")
                            Text("g").foregroundStyle(.secondary)
                        }
                    }
                }
                Card(wash: Theme.wrong) {
                    VStack(alignment: .leading, spacing: 4) {
                        Label("What went wrong first", systemImage: "exclamationmark.bubble.fill").font(.headline).foregroundStyle(Theme.ink(Theme.wrong, scheme))
                        TextField("What failed before it worked — leave empty if nothing did", text: $p.wrongFirst, axis: .vertical)
                            .lineLimit(2...6).textFieldStyle(.plain).accessibilityIdentifier("print-wrong")
                    }
                }
                Card {
                    FieldRow(symbol: "link", colour: Theme.worked, title: "Link") {
                        TextField("Web address of the model", text: $p.link).multilineTextAlignment(.trailing).textFieldStyle(.plain)
                            #if os(iOS)
                            .keyboardType(.URL).textInputAutocapitalization(.never)
                            #endif
                            .autocorrectionDisabled().accessibilityIdentifier("print-link")
                    }
                }
            }
            .navigationTitle(draft.isNew ? "New print" : "Change the print")
            .inlineTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { cancel() }.accessibilityIdentifier("print-cancel") }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }.fontWeight(.semibold).buttonStyle(.borderedProminent).tint(Theme.printed).disabled(!nameOK).accessibilityIdentifier("print-save")
                }
            }
            .screenID("print-sheet")
        }
        .tint(Theme.printed)
        .notSavedAlert()
        .macSheet(width: 520, height: 720)
        .onChange(of: picked) { _, item in
            guard let item else { return }
            Task {
                let data = try? await item.loadTransferable(type: Data.self)
                picked = nil
                setPhoto(data)
            }
        }
        #if os(iOS)
        .fullScreenCover(isPresented: $camera) { CameraView { data in setPhoto(data) }.ignoresSafeArea() }
        #endif
        .alert("The photo could not be kept", isPresented: $photoProblem) { Button("OK", role: .cancel) {} } message: {
            Text("Pick another photo, or try again.")
        }
        .interactiveDismissDisabled()
        .onAppear { if store.data.spool(p.spoolID) == nil { p.spoolID = nil } }
    }

    private func spoolLine(_ s: Spool) -> String {
        [s.title, s.placeValue.title, s.levelValue.title].joined(separator: " · ")
    }

    // MARK: From the file

    @ViewBuilder private func fromFile(_ file: PrintFile) -> some View {
        Card(wash: Theme.printed) {
            VStack(alignment: .leading, spacing: Theme.gap) {
                HStack(alignment: .top, spacing: 8) {
                    IconBadge(symbol: "doc.fill", colour: Theme.worked, size: 34)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(file.fileName).font(.subheadline.weight(.semibold)).lineLimit(2)
                        Text(file.isSliced ? "The file gave the settings, the time and the grams." : "This file holds no time and no grams: type them yourself. (A sliced file from File › Export has them.)")
                            .font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("print-file-line")
                    }
                }
                if file.plates.count > 1 {
                    Text("The file has \(file.plates.count) plates. Which one did you print?").font(.subheadline.weight(.semibold))
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: Theme.gap) {
                            ForEach(file.plates) { pl in
                                ChoiceButton(title: "Plate \(pl.index)", symbol: nil, chosen: plate == pl.index, colour: Theme.printed, id: "print-plate-\(pl.index)") { choose(pl, file) }
                                    .frame(minWidth: 84)
                            }
                        }
                    }
                }
            }
        }
    }

    private func choose(_ pl: PrintFile.Plate, _ file: PrintFile) {
        guard plate != pl.index else { return }
        plate = pl.index
        Intake.apply(pl, of: file, to: &p)
        p.spoolText = Intake.spoolWords(file, plate: pl)
        hours = pl.seconds.map { $0 / 3600 }.flatMap { $0 > 0 ? String($0) : nil } ?? ""
        minutes = pl.seconds.map { String(Int((Double($0 % 3600) / 60).rounded())) } ?? ""
        grams = pl.grams.map { $0 == $0.rounded() ? String(Int($0)) : String(format: "%.1f", $0) } ?? ""
        if let data = draft.fileData, let png = PrintFile.picture(data, file: file, plate: pl.index), let name = store.photos.keepPicture(png) {
            made.append(name)
            p.filePicture = name
        }
    }

    // MARK: Photo

    private var photoCard: some View {
        Card {
            VStack(alignment: .leading, spacing: Theme.gap) {
                ShelfPicture(name: p.picture, symbol: "camera.fill", maxPixel: 1000)
                    .frame(maxWidth: .infinity).frame(height: 190)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                Text(p.photo != nil ? "Your photo of the result." : p.filePicture != nil ? "The picture from the file. Add your photo of the result." : "Add your photo of the result.")
                    .font(.subheadline).foregroundStyle(.secondary)
                HStack(spacing: Theme.gap) {
                    #if os(iOS)
                    if CameraView.available {
                        Button { camera = true } label: { Label("Take a photo", systemImage: "camera.fill") }
                            .buttonStyle(TintButtonStyle(colour: Theme.printed)).accessibilityIdentifier("print-photo-camera")
                    }
                    #endif
                    PhotosPicker(selection: $picked, matching: .images, photoLibrary: .shared()) { Label("From Photos", systemImage: "photo.on.rectangle") }
                        .buttonStyle(TintButtonStyle(colour: Theme.printed)).accessibilityIdentifier("print-photo-pick")
                    if p.photo != nil {
                        Button { p.photo = nil } label: { Label("Remove", systemImage: "trash") }
                            .buttonStyle(TintButtonStyle(colour: Theme.storage)).accessibilityIdentifier("print-photo-remove")
                    }
                }
            }
        }
    }

    private func setPhoto(_ data: Data?) {
        guard let data, let name = store.photos.keepPhoto(data) else { photoProblem = true; return }
        // A photo that finished loading after Cancel is not kept.
        if closed { store.photos.discard(name); return }
        made.append(name)
        p.photo = name
    }

    // MARK: Cancel, Save

    /// Photo and picture files made on this page go again; the print is as it was.
    private func cancel() {
        closed = true
        for name in made { store.photos.discard(name) }
        dismiss()
    }

    private func save() {
        Keyboard.endEditing()
        var out = p
        out.name = p.name.trimmingCharacters(in: .whitespacesAndNewlines)
        out.forWhom = p.forWhom.trimmingCharacters(in: .whitespaces)
        out.sideDown = p.sideDown.trimmingCharacters(in: .whitespaces)
        out.profile = p.profile.trimmingCharacters(in: .whitespaces)
        out.wrongFirst = p.wrongFirst.trimmingCharacters(in: .whitespacesAndNewlines)
        out.link = p.link.trimmingCharacters(in: .whitespaces)
        // A day this version could not read stays as it was, unless another one was picked.
        out.day = (!draft.isNew && Day.date(p.day) == nil && day == startDay) ? p.day : Day.text(day)
        out.layerHeight = typedNumber(layer).flatMap { $0 > 0 && $0 < 2 ? $0 : nil }
        let h = Int(hours.trimmingCharacters(in: .whitespaces)) ?? 0, m = Int(minutes.trimmingCharacters(in: .whitespaces)) ?? 0
        let seconds = max(0, min(h, 999)) * 3600 + max(0, min(m, 599)) * 60
        // Untouched fields keep the exact time (the page shows whole minutes).
        let before = p.seconds
        let untouched = before != nil && hours == (before.map { $0 / 3600 }.flatMap { $0 > 0 ? String($0) : nil } ?? "") && minutes == (before.map { String(Int((Double($0 % 3600) / 60).rounded())) } ?? "")
        out.seconds = untouched ? before : (seconds > 0 ? seconds : nil)
        out.grams = typedNumber(grams).flatMap { $0 > 0 && $0 < 100_000 ? $0 : nil }
        // The spool's words are kept with the print, so it still says them after the spool is removed.
        if let s = store.data.spool(out.spoolID) { out.spoolText = s.title } else { out.spoolID = nil }
        guard store.savePrint(out, wasWaiting: draft.thingID) else { return }
        // Pictures made on this page that the saved print does not use go again.
        for name in made where name != out.photo && name != out.filePicture { store.photos.discard(name) }
        dismiss()
        if draft.isNew { onSaved(out) }
    }
}

#if os(iOS)
import UIKit

/// The camera, for a photo of the result.
struct CameraView: UIViewControllerRepresentable {
    static var available: Bool { UIImagePickerController.isSourceTypeAvailable(.camera) }
    var onPhoto: (Data?) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let c = UIImagePickerController()
        c.sourceType = .camera
        c.delegate = context.coordinator
        return c
    }
    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CameraView
        init(_ parent: CameraView) { self.parent = parent }
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            let data = (info[.originalImage] as? UIImage)?.jpegData(compressionQuality: 0.9)
            parent.dismiss()
            parent.onPhoto(data)
        }
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { parent.dismiss() }
    }
}
#endif
