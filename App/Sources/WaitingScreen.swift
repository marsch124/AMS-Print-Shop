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
    @EnvironmentObject private var reminders: Reminders
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @State var thing: Thing
    var isNew: Bool
    @State private var hours = 1
    @State private var minutes = 0
    @State private var timeSet = false
    @State private var timePicked = false
    @State private var removing = false
    @State private var pickingFile = false
    @State private var pickedFile: URL?
    @State private var fileGone = false
    @FocusState private var nameFocus: Bool

    private var nameOK: Bool { !thing.name.trimmingCharacters(in: .whitespaces).isEmpty }

    var body: some View {
        NavigationStack {
            Page {
                // First on the page: starting a print is what a waiting thing is opened for most.
                if !isNew { printingCard }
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
        // A start or stop made on another device while this page is open shows here too.
        .onChange(of: store.data.thing(thing.id)?.startedAt) { _, now in
            guard !isNew, let live = store.data.thing(thing.id) else { return }
            thing.startedAt = now; thing.printSeconds = live.printSeconds
        }
        .onChange(of: hours) { _, _ in if timeSet { timePicked = true } }
        .onChange(of: minutes) { _, _ in if timeSet { timePicked = true } }
        .onAppear {
            if isNew { nameFocus = true }
            if !timeSet, let s = thing.printSeconds, s > 0 {
                // To the next five minutes, so the reminder never comes too early.
                let m = min(72 * 60 + 55, ((s + 299) / 300) * 5)
                hours = m / 60; minutes = m % 60
            }
            // After this pass, a change of the two pickers is his own.
            DispatchQueue.main.async { timeSet = true }
        }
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

    // MARK: Printing now

    /// "I started the print": how long it takes is picked, and the app reminds him when it should be finished.
    @ViewBuilder private var printingCard: some View {
        Card(wash: Theme.waiting) {
            VStack(alignment: .leading, spacing: Theme.gap) {
                Label("Printing now", systemImage: "timer").font(.subheadline.weight(.bold)).foregroundStyle(Theme.ink(Theme.waiting, scheme))
                if thing.isPrinting {
                    TimelineView(.periodic(from: .now, by: 30)) { context in
                        Text(PrintingLine.words(thing, now: context.date)).font(.body.weight(.semibold)).fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("thing-printing-line")
                    }
                    switch reminders.allowed {
                    case .yes:
                        if let problem = reminders.problem(for: thing) {
                            Text(problem).font(.footnote.weight(.semibold)).foregroundStyle(Theme.ink(Theme.waiting, scheme)).fixedSize(horizontal: false, vertical: true)
                                .accessibilityIdentifier("thing-notice-problem")
                        } else if let done = thing.doneAt, done > Date() {
                            Text("A notice comes when it should be finished.").font(.footnote).foregroundStyle(.secondary)
                        }
                    case .no:
                        Text("Notices are switched off for Print Shop on this \(Device.word), so it cannot remind you here. Switch them on in the system's Settings, under Notifications.")
                            .font(.footnote.weight(.semibold)).foregroundStyle(Theme.ink(Theme.waiting, scheme)).fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("thing-notices-off")
                    case .unknown:
                        Text("This \(Device.word) has not been allowed to send notices yet, so it will not remind you here.")
                            .font(.footnote.weight(.semibold)).foregroundStyle(Theme.ink(Theme.waiting, scheme)).fixedSize(horizontal: false, vertical: true)
                        Button { Task { @MainActor in _ = await reminders.ask(); reminders.follow(store.data.liveThings) } } label: { Label("Allow notices on this \(Device.word)", systemImage: "bell.fill") }
                            .buttonStyle(TintButtonStyle(colour: Theme.waiting)).accessibilityIdentifier("thing-allow-notices")
                    }
                    Button { stopPrinting() } label: { Label("Not printing any more — stop the reminder", systemImage: "bell.slash.fill") }
                        .buttonStyle(TintButtonStyle(colour: Theme.waiting)).accessibilityIdentifier("thing-stop")
                } else {
                    FieldRow(symbol: "clock.fill", colour: Theme.waiting, title: "It takes") {
                        Picker("Hours", selection: $hours) { ForEach(0...72, id: \.self) { Text("\($0) h").tag($0) } }
                            .labelsHidden().pickerStyle(.menu).fixedSize().accessibilityIdentifier("thing-hours")
                        Picker("Minutes", selection: $minutes) { ForEach(Array(stride(from: 0, through: 55, by: 5)), id: \.self) { Text("\($0) min").tag($0) } }
                            .labelsHidden().pickerStyle(.menu).fixedSize().accessibilityIdentifier("thing-minutes")
                    }
                    Button { startPrinting() } label: { Label("I started the print — remind me", systemImage: "bell.fill") }
                        .buttonStyle(MainButtonStyle(colour: Theme.waiting)).accessibilityIdentifier("thing-start")
                        .disabled(hours == 0 && minutes == 0 || !nameOK).opacity(hours == 0 && minutes == 0 || !nameOK ? 0.5 : 1)
                    Text("Bambu Studio shows the time after slicing. " + (reminders.allowed == .no
                         ? "Notices are switched off for Print Shop on this \(Device.word): the list shows the time, but no notice comes here."
                         : "A notice comes when the print should be finished.") + " Changes on this page are saved with it.")
                        .font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .screenID("thing-printing-card")
    }

    private func startPrinting() {
        let seconds = (hours * 60 + minutes) * 60
        // One save: the page's words and the start together.
        guard seconds > 0, nameOK, save(starting: seconds), let now = store.data.thing(thing.id) else { return }
        thing = now
        Task { @MainActor in
            // The system asks once whether notices are allowed. Allowed: the page closes and the list shows the time.
            // Not allowed: the page stays and says so.
            let ok = await reminders.ask()
            reminders.follow(store.data.liveThings, listRead: store.hasReadSharedFile)
            if ok { dismiss() }
        }
    }

    private func stopPrinting() {
        guard store.stopPrint(thing.id) else { return }
        thing.startedAt = nil
    }

    @discardableResult
    private func save(starting seconds: Int? = nil) -> Bool {
        Keyboard.endEditing()
        var out = thing
        out.name = thing.name.trimmingCharacters(in: .whitespacesAndNewlines)
        out.forWhom = thing.forWhom.trimmingCharacters(in: .whitespaces)
        out.link = thing.link.trimmingCharacters(in: .whitespaces)
        out.note = thing.note.trimmingCharacters(in: .whitespacesAndNewlines)
        // Whether it is printing is never changed by Save: another device may have started or stopped the print
        // while this page was open.
        if !isNew {
            // Printed or removed on another device while this page was open: saving would bring it back.
            guard let now = store.data.thing(out.id) else {
                store.notSaved = "This thing is no longer on the waiting list: it was printed or removed on another device. Close this page with Cancel."
                return false
            }
            out.startedAt = now.startedAt; out.printSeconds = now.printSeconds
            // A time he picked is kept for the start, also when he only saves.
            if timePicked, !out.isPrinting, hours * 60 + minutes > 0 { out.printSeconds = (hours * 60 + minutes) * 60 }
        }
        if let seconds { out.printSeconds = seconds; out.startedAt = .stamp }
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
