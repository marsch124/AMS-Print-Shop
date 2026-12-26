import SwiftUI
import PrintCore

/// Every print (green), newest first.
struct PrintedScreen: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var nav: Nav
    @EnvironmentObject private var intake: Intake

    @Environment(\.colorScheme) private var scheme
    @State private var search = PrintSearch()

    var body: some View {
        let all = store.data.livePrints
        let prints = store.data.prints(matching: search)
        Page(maxWidth: 1100) {
            Button { intake.pick() } label: { Label("Add a print from its file", systemImage: "doc.badge.plus") }
                .buttonStyle(MainButtonStyle(colour: Theme.printed)).accessibilityIdentifier("printed-add")
                .disabled(store.needsUpdate).frame(maxWidth: 640)
            Text("In Bambu Studio: File › Save Project As gives the settings. File › Export › Export plate sliced file also gives the time and the grams.")
                .font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true).padding(.leading, 4)
            if all.isEmpty {
                Text("Nothing printed yet.").font(.subheadline).foregroundStyle(.secondary).padding(.leading, 4).accessibilityIdentifier("printed-empty")
            } else {
                finder(all: all.count, found: prints.count)
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: Theme.gap, alignment: .top)], spacing: Theme.gap) {
                ForEach(prints) { p in
                    Button { nav.open(.print(p.id)) } label: {
                        Card { PrintTile(print: p, height: 120) }
                    }
                    .buttonStyle(.plain).accessibilityIdentifier("printed-\(p.name)")
                }
            }
        }
        .navigationTitle("Printed")
        .inlineTitle()
        .tint(Theme.printed)
        .screenID("printed-screen")
        // A spool or a person that is no longer in any print cannot stay picked.
        .onChange(of: store.data.printSpools) { _, now in if let s = search.spool, !now.contains(s) { search.spool = nil } }
        .onChange(of: store.data.printPeople) { _, now in if let w = search.whom, !now.contains(w) { search.whom = nil } }
    }

    /// Finding a print again: words, and three quick picks.
    private func finder(all: Int, found: Int) -> some View {
        let spools = store.data.printSpools, people = store.data.printPeople
        return Card {
            VStack(alignment: .leading, spacing: Theme.gap) {
                HStack(spacing: 8) {
                    IconBadge(symbol: "magnifyingglass", colour: Theme.printed, size: 34)
                    TextField("Name, material, person, problem", text: $search.text).textFieldStyle(.plain).autocorrectionDisabled()
                        .accessibilityIdentifier("printed-search")
                }
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: Theme.gap) { picks(spools: spools, people: people) }
                    VStack(spacing: Theme.gap) { picks(spools: spools, people: people) }
                }
                if search.isOn {
                    HStack(spacing: 8) {
                        Text(found == 0 ? "No print matches." : "\(found) of \(count(all, "print"))").font(.subheadline.weight(.semibold))
                            .foregroundStyle(found == 0 ? Color.secondary : Color.primary).accessibilityIdentifier("printed-found")
                        Spacer(minLength: 4)
                        Button("Show all") { search = PrintSearch(); Keyboard.endEditing() }
                            .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink(Theme.printed, scheme)).buttonStyle(.plain)
                            .frame(minHeight: 36).contentShape(Rectangle()).accessibilityIdentifier("printed-show-all")
                    }
                }
            }
        }
        .frame(maxWidth: 640, alignment: .leading)
        .screenID("printed-finder")
    }

    @ViewBuilder private func picks(spools: [String], people: [String]) -> some View {
        if !spools.isEmpty {
            Menu {
                Button("Every spool") { search.spool = nil }
                ForEach(spools, id: \.self) { s in Button(s) { search.spool = s } }
            } label: { pick(search.spool ?? "Spool", symbol: "circle.circle.fill", colour: Theme.spools, on: search.spool != nil) }
                .buttonStyle(.plain).accessibilityIdentifier("printed-pick-spool")
        }
        if !people.isEmpty {
            Menu {
                Button("Everyone") { search.whom = nil }
                ForEach(people, id: \.self) { w in Button(w) { search.whom = w } }
            } label: { pick(search.whom ?? "For whom", symbol: "person.fill", colour: Theme.who, on: search.whom != nil) }
                .buttonStyle(.plain).accessibilityIdentifier("printed-pick-whom")
        }
        Button { search.wentWrong.toggle() } label: { pick("Went wrong", symbol: "exclamationmark.bubble.fill", colour: Theme.wrong, on: search.wentWrong) }
            .buttonStyle(.plain).accessibilityIdentifier("printed-pick-wrong").accessibilityAddTraits(search.wentWrong ? .isSelected : [])
    }

    /// One quick pick: full colour when it is on, washed when it is off — like every choice in the app.
    private func pick(_ title: String, symbol: String, colour: Color, on: Bool) -> some View {
        HStack(spacing: 5) {
            Image(systemName: symbol).font(.system(size: 17, weight: .bold))
            Text(title).font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
        }
        .padding(.horizontal, 8)
        .foregroundStyle(on ? Color.white : Theme.ink(colour, scheme))
        .frame(maxWidth: .infinity, minHeight: 44)
        .background(on ? colour : Theme.wash(colour, scheme), in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
    }
}

/// One print: the photo, for whom and when, what worked, what went wrong first. "Print it again".
struct PrintScreen: View {
    var printID: String
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var nav: Nav
    @EnvironmentObject private var intake: Intake
    @Environment(\.colorScheme) private var scheme
    @State private var removing = false
    @State private var again: String?

    var body: some View {
        if let p = store.data.print(printID) { page(p) }
        else {
            Page { Text("This print was removed.").font(.subheadline).foregroundStyle(.secondary).accessibilityIdentifier("print-gone") }
                .navigationTitle("Print").inlineTitle()
        }
    }

    private func page(_ p: PrintRecord) -> some View {
        Page(maxWidth: 760) {
            ShelfPicture(name: p.picture, symbol: "camera.fill", maxPixel: 1600)
                .frame(maxWidth: .infinity).frame(height: 230)
                .clipShape(RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
            if p.photo == nil {
                Button { intake.edit(p) } label: { Label("Add your photo of the result", systemImage: "camera.fill") }
                    .buttonStyle(TintButtonStyle(colour: Theme.printed)).accessibilityIdentifier("print-add-photo")
            }
            Text(p.name).font(.title2.weight(.bold)).fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("print-title")
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) { chips(p) }
                VStack(alignment: .leading, spacing: 4) { chips(p) }
            }
            .font(.subheadline.weight(.semibold))

            Card(wash: Theme.worked) {
                VStack(alignment: .leading, spacing: Theme.gap) {
                    Label("What worked", systemImage: "slider.horizontal.3").font(.title3.weight(.bold)).foregroundStyle(Theme.ink(Theme.worked, scheme))
                    let spool = store.data.spool(p.spoolID)?.title ?? p.spoolText
                    FactRow(symbol: "circle.circle.fill", colour: Theme.spools, title: "Spool", value: spool.isEmpty ? "Not noted" : spool, id: "print-fact-spool")
                    FactRow(symbol: "square.stack.3d.up.fill", colour: Theme.worked, title: "Layer", value: p.layerHeight.map(Words.layer) ?? "Not noted", id: "print-fact-layer")
                    FactRow(symbol: "building.columns.fill", colour: Theme.settings, title: "Supports", value: p.supportsValue?.title ?? "Not noted", id: "print-fact-supports")
                    FactRow(symbol: "arrow.down.to.line", colour: Theme.waiting, title: "Side down", value: p.sideDown.isEmpty ? "Not noted" : p.sideDown, id: "print-fact-side")
                    if !p.profile.isEmpty {
                        FactRow(symbol: "doc.text.fill", colour: Theme.worked, title: "Profile", value: p.profile, id: "print-fact-profile")
                    }
                    FactRow(symbol: "clock.fill", colour: Theme.printed, title: "Time", value: p.seconds.map { Words.time(seconds: $0) } ?? "Not noted", id: "print-fact-time")
                    FactRow(symbol: "scalemass.fill", colour: Theme.printed, title: "Used", value: p.grams.map(Words.grams) ?? "Not noted", id: "print-fact-grams")
                }
            }
            if !p.wrongFirst.isEmpty {
                Card(wash: Theme.wrong) {
                    VStack(alignment: .leading, spacing: 4) {
                        Label("What went wrong first", systemImage: "exclamationmark.bubble.fill").font(.title3.weight(.bold)).foregroundStyle(Theme.ink(Theme.wrong, scheme))
                        Text(p.wrongFirst).font(.body).fixedSize(horizontal: false, vertical: true).textSelection(.enabled).accessibilityIdentifier("print-wrong-text")
                    }
                }
            }
            if !p.fileName.isEmpty || p.linkURL != nil {
                Card {
                    VStack(alignment: .leading, spacing: Theme.gap) {
                        if !p.fileName.isEmpty {
                            FactRow(symbol: "doc.fill", colour: Theme.worked, title: "File", value: p.fileName, id: "print-fact-file")
                        }
                        if let url = p.linkURL {
                            Button { openLink(url) } label: { Label("Open the link", systemImage: "safari.fill") }
                                .buttonStyle(TintButtonStyle(colour: Theme.worked)).accessibilityIdentifier("print-open-link")
                        }
                    }
                }
            }
            Button {
                if let t = store.printAgain(p) { again = t.name }
            } label: { Label("Print it again", systemImage: "arrow.uturn.backward") }
                .buttonStyle(MainButtonStyle(colour: Theme.waiting)).accessibilityIdentifier("print-again")
            Text("Puts it at the end of the waiting list. This print stays here.").font(.footnote).foregroundStyle(.secondary).padding(.leading, 4)
            Button { removing = true } label: { Label("Remove the print", systemImage: "trash") }
                .buttonStyle(TintButtonStyle(colour: Theme.storage)).accessibilityIdentifier("print-remove")
        }
        .navigationTitle("Print")
        .inlineTitle()
        .tint(Theme.printed)
        .toolbar {
            ToolbarItem(placement: .primaryAction) { Button("Change") { intake.edit(p) }.accessibilityIdentifier("print-edit") }
        }
        .screenID("print-screen")
        .confirmationDialog("Remove \"\(p.name)\"?", isPresented: $removing, titleVisibility: .visible) {
            Button("Remove", role: .destructive) { if store.removePrint(p.id) { nav.back() } }
            Button("Cancel", role: .cancel) {}
        }
        .alert("On the waiting list", isPresented: Binding(get: { again != nil }, set: { if !$0 { again = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text("\"\(again ?? "")\" is at the end of the waiting list.") }
    }

    @ViewBuilder private func chips(_ p: PrintRecord) -> some View {
        if !p.forWhom.isEmpty { Label(p.forWhom, systemImage: "person.fill").foregroundStyle(Theme.ink(Theme.who, scheme)) }
        Label(niceDay(p.day), systemImage: "calendar").foregroundStyle(.secondary)
        if p.worked { Label("It worked", systemImage: "checkmark.circle.fill").foregroundStyle(Theme.ink(Theme.printed, scheme)).accessibilityIdentifier("print-worked-chip") }
        else { Label("Did not work", systemImage: "xmark.circle.fill").foregroundStyle(Theme.ink(Theme.wrong, scheme)).accessibilityIdentifier("print-worked-chip") }
    }
}
