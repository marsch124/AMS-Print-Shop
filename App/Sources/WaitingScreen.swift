import SwiftUI
import UniformTypeIdentifiers
import PrintCore

/// Everything waiting to be printed (orange), in his own order: hold a row and drag it.
struct WaitingScreen: View {
    @EnvironmentObject private var store: Store
    @Environment(\.colorScheme) private var scheme
    @State private var adding = false
    @State private var editing: Thing?

    var body: some View {
        let things = store.data.liveThings
        List {
            Section {
                Button { adding = true } label: { Label("Add a thing", systemImage: "plus") }
                    .buttonStyle(MainButtonStyle(colour: Theme.waiting)).accessibilityIdentifier("waiting-add")
                    .disabled(store.needsUpdate)
                    .listRowInsets(EdgeInsets(top: 4, leading: Theme.edge, bottom: 4, trailing: Theme.edge))
                    .listRowBackground(Color.clear).listRowSeparator(.hidden)
                if things.isEmpty {
                    Text("Nothing is waiting.").font(.subheadline).foregroundStyle(.secondary)
                        .listRowBackground(Color.clear).listRowSeparator(.hidden).accessibilityIdentifier("waiting-empty")
                } else if things.count > 1 {
                    Label("Hold a row and drag it to change the order.", systemImage: "line.3.horizontal")
                        .font(.footnote).foregroundStyle(Theme.ink(Theme.waiting, scheme))
                        .listRowInsets(EdgeInsets(top: 0, leading: Theme.edge + 4, bottom: 0, trailing: Theme.edge))
                        .listRowBackground(Color.clear).listRowSeparator(.hidden)
                }
            }
            Section {
                ForEach(things) { t in
                    Button { editing = t } label: { ThingRow(thing: t, handle: things.count > 1) }
                        .buttonStyle(.plain)
                        .padding(Theme.inner)
                        .background(Theme.wash(Theme.waiting, scheme), in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
                        .listRowInsets(EdgeInsets(top: 3, leading: Theme.edge, bottom: 3, trailing: Theme.edge))
                        .listRowBackground(Color.clear).listRowSeparator(.hidden)
                        .accessibilityIdentifier("waiting-thing-\(t.name)")
                }
                .onMove { from, to in
                    var ids = things.map(\.id)
                    ids.move(fromOffsets: from, toOffset: to)
                    store.reorderThings(ids)
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(Theme.page)
        .frame(maxWidth: 640).frame(maxWidth: .infinity).background(Theme.page)
        .navigationTitle("Waiting")
        .inlineTitle()
        .tint(Theme.waiting)
        .screenID("waiting-screen")
        .sheet(isPresented: $adding) { ThingSheet(thing: Thing(name: ""), isNew: true) }
        .sheet(item: $editing) { ThingSheet(thing: $0, isNew: false) }
    }
}

/// A thing to print: name, for whom, where it comes from, a link, a file's name, a note. Cancel and Save.
struct ThingSheet: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var intake: Intake
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @State var thing: Thing
    var isNew: Bool
    @State private var removing = false
    @State private var pickingFile = false
    @State private var pickedFile: URL?
    @State private var fileGone = false
    @FocusState private var nameFocus: Bool

    private var nameOK: Bool { !thing.name.trimmingCharacters(in: .whitespaces).isEmpty }

    var body: some View {
        NavigationStack {
            Page {
                Card {
                    VStack(alignment: .leading, spacing: Theme.gap) {
                        FieldRow(symbol: "textformat", colour: Theme.waiting, title: "Name") {
                            TextField("What you want to print", text: $thing.name).multilineTextAlignment(.trailing).textFieldStyle(.plain)
                                .focused($nameFocus).accessibilityIdentifier("thing-name")
                        }
                        Divider()
                        WhomPicker(name: $thing.forWhom, people: store.data.people, idPrefix: "thing")
                    }
                }
                Card {
                    VStack(alignment: .leading, spacing: Theme.gap) {
                        Text("Where it comes from").font(.subheadline.weight(.bold)).foregroundStyle(Theme.ink(Theme.waiting, scheme))
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: Theme.gap), GridItem(.flexible(), spacing: Theme.gap)], spacing: Theme.gap) {
                            ForEach(Source.allCases) { s in
                                ChoiceButton(title: s.title, symbol: s.symbol, chosen: thing.sourceValue == s, colour: Theme.waiting, id: "thing-source-\(s.rawValue)") { thing.source = s.rawValue }
                            }
                        }
                    }
                }
                Card {
                    VStack(alignment: .leading, spacing: Theme.gap) {
                        FieldRow(symbol: "link", colour: Theme.worked, title: "Link") {
                            TextField("Web address of the model", text: $thing.link).multilineTextAlignment(.trailing).textFieldStyle(.plain)
                                #if os(iOS)
                                .keyboardType(.URL).textInputAutocapitalization(.never)
                                #endif
                                .autocorrectionDisabled().accessibilityIdentifier("thing-link")
                        }
                        if let url = thing.linkURL {
                            Button { openLink(url) } label: { Label("Open the link", systemImage: "safari.fill") }
                                .buttonStyle(TintButtonStyle(colour: Theme.worked)).accessibilityIdentifier("thing-open-link")
                        }
                        Divider()
                        FieldRow(symbol: "doc.fill", colour: Theme.worked, title: "File") {
                            Text(thing.fileName.isEmpty ? "None" : thing.fileName).font(.body).foregroundStyle(thing.fileName.isEmpty ? .secondary : .primary)
                                .lineLimit(1).truncationMode(.middle).accessibilityIdentifier("thing-file")
                        }
                        #if os(macOS)
                        HStack(spacing: Theme.gap) {
                            Button { pickingFile = true } label: { Label(thing.fileName.isEmpty ? "Pick the file" : "Pick another file", systemImage: "folder.fill") }
                                .buttonStyle(TintButtonStyle(colour: Theme.worked)).accessibilityIdentifier("thing-pick-file")
                            if !isNew, pickedFile == nil, ThingFiles.has(thing.id) {
                                Button { if !ThingFiles.show(thing.id) { fileGone = true } } label: { Label("Show in Finder", systemImage: "magnifyingglass") }
                                    .buttonStyle(TintButtonStyle(colour: Theme.worked)).accessibilityIdentifier("thing-show-file")
                            }
                        }
                        #else
                        Text(thing.fileName.isEmpty ? "Pick the model's file on the Mac; its name then shows here." : "The file is on the Mac it was picked on.")
                            .font(.footnote).foregroundStyle(.secondary)
                        #endif
                    }
                }
                Card {
                    VStack(alignment: .leading, spacing: 4) {
                        Label("Note", systemImage: "note.text").font(.subheadline.weight(.bold)).foregroundStyle(Theme.ink(Theme.waiting, scheme))
                        TextField("Size, colour, anything to remember", text: $thing.note, axis: .vertical).lineLimit(2...6).textFieldStyle(.plain)
                            .accessibilityIdentifier("thing-note")
                    }
                }
                if !isNew {
                    Button { printedIt() } label: { Label("I printed it — add its file", systemImage: "checkmark.seal.fill") }
                        .buttonStyle(MainButtonStyle(colour: Theme.printed)).accessibilityIdentifier("thing-printed")
                    Text("Asks for the print file from Bambu Studio and moves this thing to Printed. Changes on this page are saved first.")
                        .font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true).padding(.leading, 4)
                    Button { removing = true } label: { Label("Remove from the list", systemImage: "trash") }
                        .buttonStyle(TintButtonStyle(colour: Theme.storage)).accessibilityIdentifier("thing-remove")
                }
            }
            .navigationTitle(isNew ? "New thing" : "A thing to print")
            .inlineTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.accessibilityIdentifier("thing-cancel") }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { if save() { dismiss() } }.fontWeight(.semibold).buttonStyle(.borderedProminent).tint(Theme.waiting).disabled(!nameOK).accessibilityIdentifier("thing-save")
                }
            }
            .screenID("thing-sheet")
        }
        .tint(Theme.waiting)
        .notSavedAlert()
        .macSheet(width: 500, height: 640)
        .interactiveDismissDisabled()
        .onAppear { if isNew { nameFocus = true } }
        .fileImporter(isPresented: $pickingFile, allowedContentTypes: [.item]) { result in
            if case .success(let url) = result { pickedFile = url; thing.fileName = url.lastPathComponent }
        }
        .confirmationDialog("Remove \"\(thing.name)\" from the waiting list?", isPresented: $removing, titleVisibility: .visible) {
            Button("Remove", role: .destructive) { if store.removeThing(thing.id) { dismiss() } }
            Button("Cancel", role: .cancel) {}
        }
        .alert("The file is no longer where it was", isPresented: $fileGone) { Button("OK", role: .cancel) {} } message: {
            Text("Pick it again if you still need it.")
        }
    }

    @discardableResult
    private func save() -> Bool {
        Keyboard.endEditing()
        var out = thing
        out.name = thing.name.trimmingCharacters(in: .whitespacesAndNewlines)
        out.forWhom = thing.forWhom.trimmingCharacters(in: .whitespaces)
        out.link = thing.link.trimmingCharacters(in: .whitespaces)
        out.note = thing.note.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !out.name.isEmpty, store.saveThing(out) else { return false }
        if let pickedFile { ThingFiles.remember(pickedFile, for: out.id) }
        return true
    }

    private func printedIt() {
        guard nameOK, save(), let now = store.data.thing(thing.id) else { return }
        dismiss()
        // The file picker opens once this page has closed.
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 600_000_000)
            intake.pick(for: now)
        }
    }
}
