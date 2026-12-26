import SwiftUI
import PrintCore

/// Every print (green), newest first.
struct PrintedScreen: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var nav: Nav
    @EnvironmentObject private var intake: Intake

    var body: some View {
        let prints = store.data.livePrints
        Page(maxWidth: 1100) {
            Button { intake.pick() } label: { Label("Add a print from its file", systemImage: "doc.badge.plus") }
                .buttonStyle(MainButtonStyle(colour: Theme.printed)).accessibilityIdentifier("printed-add")
                .disabled(store.needsUpdate).frame(maxWidth: 640)
            Text("In Bambu Studio: File › Save Project As gives the settings. File › Export › Export plate sliced file also gives the time and the grams.")
                .font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true).padding(.leading, 4)
            if prints.isEmpty {
                Text("Nothing printed yet.").font(.subheadline).foregroundStyle(.secondary).padding(.leading, 4).accessibilityIdentifier("printed-empty")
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
