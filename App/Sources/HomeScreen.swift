import SwiftUI
import PrintCore

/// The first page: what is waiting (orange), the spools (violet), what was printed (green).
/// On a wide window the three parts stand side by side.
struct HomeScreen: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var nav: Nav
    @EnvironmentObject private var intake: Intake
    @Environment(\.colorScheme) private var scheme
    @State private var addingThing = false
    @State private var addingSpool = false
    @State private var editingThing: Thing?
    @State private var editingSpool: Spool?

    var body: some View {
        GeometryReader { geo in
            let wide = geo.size.width >= 900
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.gap) {
                    notices
                    if wide {
                        HStack(alignment: .top, spacing: Theme.gap) {
                            waiting(limit: 9); spools(wide: true); printed(limit: 6, columns: 2)
                        }
                    } else {
                        waiting(limit: 3); spools(wide: false); printed(limit: 3, columns: 3)
                    }
                }
                .padding(Theme.edge)
                .frame(maxWidth: wide ? 1500 : 640)
                .frame(maxWidth: .infinity)
            }
            .background(Theme.page)
        }
        .navigationTitle("Print Shop")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { nav.open(.settings) } label: { Label("Settings", systemImage: "gearshape.fill") }
                    .tint(Theme.settings).accessibilityIdentifier("home-settings")
            }
        }
        .screenID("home-screen")
        .sheet(isPresented: $addingThing) { ThingSheet(thing: Thing(name: ""), isNew: true) }
        .sheet(item: $editingThing) { ThingSheet(thing: $0, isNew: false) }
        .sheet(isPresented: $addingSpool) { SpoolSheet(spool: Spool(), isNew: true) }
        .sheet(item: $editingSpool) { SpoolSheet(spool: $0, isNew: false) }
        .onAppear {
            guard store.isTestRun else { return }
            if PictureArgs.sheet == "thing" { addingThing = true }
            if PictureArgs.sheet == "printing" { editingThing = store.data.liveThings.first { $0.isPrinting } }
            if PictureArgs.sheet == "waitingthing" { editingThing = store.data.liveThings.first { !$0.isPrinting } }
            if PictureArgs.sheet == "spool" { editingSpool = store.data.liveSpools.first }
        }
    }

    // MARK: Lines about saving

    @ViewBuilder private var notices: some View {
        if store.ownCopyUnreadable {
            NoticeCard(text: "The copy kept on this \(Device.word) could not be read. It was set aside, not removed. What is in iCloud is shown; something added without internet may be missing.", alarm: true, id: "notice-unreadable")
        }
        if let notice = store.storageNotice { NoticeCard(text: notice, alarm: store.fileState == .damaged) }
        if let problem = store.saveProblem {
            NoticeCard(text: "Not saved to iCloud: \(problem) It is kept on this \(Device.word) and tried again.", alarm: true, id: "notice-save")
        }
        if store.fileState == .looking, store.storageNotice != nil {
            Button("Nothing from before — start now") { store.startWithoutWaiting() }
                .buttonStyle(TintButtonStyle(colour: Theme.storage)).accessibilityIdentifier("home-start-without-waiting")
        }
        if store.fileState == .damaged {
            Button("Go on with what this \(Device.word) holds") { store.keepThisDevice() }
                .buttonStyle(TintButtonStyle(colour: Theme.storage)).accessibilityIdentifier("home-keep-this-device")
        }
        if ProcessInfo.processInfo.isiOSAppOnMac {
            NoticeCard(text: "This is the iPhone edition running on your Mac. In TestFlight, pick the Mac edition for the full window.", id: "notice-edition")
        }
        if let problem = store.bringInProblem { NoticeCard(text: problem, alarm: true, id: "notice-bring-in") }
        if let note = store.broughtInNote {
            Card(wash: Theme.storage) {
                HStack(alignment: .top, spacing: 8) {
                    IconBadge(symbol: "tray.and.arrow.down.fill", colour: Theme.storage, size: 30)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(note).font(.subheadline).fixedSize(horizontal: false, vertical: true)
                        Button("Close") { store.closeBroughtInNote() }
                            .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink(Theme.storage, scheme))
                            .buttonStyle(.plain).accessibilityIdentifier("home-brought-in-close")
                    }
                }
            }
            .screenID("home-brought-in")
        }
    }

    // MARK: Waiting

    private func waiting(limit: Int) -> some View {
        let things = store.data.liveThings
        return Card(wash: Theme.waiting) {
            VStack(alignment: .leading, spacing: Theme.gap) {
                PartHeader(title: "Waiting", symbol: "tray.full.fill", colour: Theme.waiting, count: things.count, id: "home-waiting") { nav.open(.waiting) }
                if things.isEmpty {
                    Text("Nothing is waiting. Add the next thing you want to print — an idea is enough.")
                        .font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                ForEach(things.prefix(limit)) { t in
                    Button { editingThing = t } label: { ThingRow(thing: t, handle: false) }
                        .buttonStyle(.plain).accessibilityIdentifier("home-thing-\(t.name)")
                }
                if things.count > limit {
                    Text("and \(things.count - limit) more").font(.subheadline).foregroundStyle(.secondary)
                }
                Button { addingThing = true } label: { Label("Add a thing", systemImage: "plus") }
                    .buttonStyle(MainButtonStyle(colour: Theme.waiting)).accessibilityIdentifier("home-add-thing")
                    .disabled(store.needsUpdate)
            }
        }
        .screenID("home-waiting-card")
    }

    // MARK: Spools

    private func spools(wide: Bool) -> some View {
        let all = store.data.liveSpools
        return Card(wash: Theme.spools) {
            VStack(alignment: .leading, spacing: Theme.gap) {
                PartHeader(title: "Spools", symbol: "circle.circle.fill", colour: Theme.spools, count: all.count, id: "home-spools") { nav.open(.spools) }
                if all.isEmpty {
                    Text("No spool yet. Add the spools you have, and tap how full each one is.")
                        .font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    Button { addingSpool = true } label: { Label("Add a spool", systemImage: "plus") }
                        .buttonStyle(MainButtonStyle(colour: Theme.spools)).accessibilityIdentifier("home-add-spool")
                        .disabled(store.needsUpdate)
                } else if wide {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 84), spacing: 4, alignment: .top)], alignment: .leading, spacing: 10) {
                        ForEach(all) { s in spoolButton(s) }
                    }
                } else {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(alignment: .top, spacing: 4) { ForEach(all) { s in spoolButton(s).frame(width: 70) } }
                    }
                }
            }
        }
        .screenID("home-spools-card")
    }

    private func spoolButton(_ s: Spool) -> some View {
        Button { editingSpool = s } label: { SpoolTile(spool: s) }
            .buttonStyle(.plain).accessibilityIdentifier("home-spool-\(s.title)")
    }

    // MARK: Printed

    private func printed(limit: Int, columns: Int) -> some View {
        let all = store.data.livePrints
        return Card(wash: Theme.printed) {
            VStack(alignment: .leading, spacing: Theme.gap) {
                PartHeader(title: "Printed", symbol: "checkmark.seal.fill", colour: Theme.printed, count: all.count, id: "home-printed") { nav.open(.printed) }
                if all.isEmpty {
                    Text("Nothing printed yet. After a print, hand the app the file you saved in Bambu Studio.")
                        .font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                } else {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6, alignment: .top), count: columns), spacing: 6) {
                        ForEach(all.prefix(limit)) { p in
                            Button { nav.path = [.printed, .print(p.id)] } label: { PrintTile(print: p, height: columns == 2 ? 120 : 84) }
                                .buttonStyle(.plain).accessibilityIdentifier("home-print-\(p.name)")
                        }
                    }
                }
                Button { intake.pick() } label: { Label("Add a print from its file", systemImage: "doc.badge.plus") }
                    .buttonStyle(MainButtonStyle(colour: Theme.printed)).accessibilityIdentifier("home-add-print")
                    .disabled(store.needsUpdate)
            }
        }
        .screenID("home-printed-card")
    }
}

/// One thing on the waiting list: a large badge for where it comes from, its name, for whom, link or file.
struct ThingRow: View {
    var thing: Thing
    /// The three lines that say "hold and drag".
    var handle: Bool
    @EnvironmentObject private var reminders: Reminders
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        HStack(spacing: 8) {
            IconBadge(symbol: thing.sourceValue.symbol, colour: Theme.waiting, size: 38)
            VStack(alignment: .leading, spacing: 1) {
                Text(thing.name).font(.body.weight(.semibold)).foregroundStyle(.primary).lineLimit(2)
                HStack(spacing: 8) {
                    if !thing.forWhom.isEmpty {
                        Label(thing.forWhom, systemImage: "person.fill").font(.footnote.weight(.semibold)).foregroundStyle(Theme.ink(Theme.who, scheme))
                    }
                    Text(thing.sourceValue.title).font(.footnote).foregroundStyle(.secondary)
                    if thing.linkURL != nil { Image(systemName: "link").font(.footnote).foregroundStyle(Theme.ink(Theme.worked, scheme)).accessibilityLabel("has a link") }
                    if !thing.fileName.isEmpty { Image(systemName: "doc.fill").font(.footnote).foregroundStyle(Theme.ink(Theme.worked, scheme)).accessibilityLabel("has a file") }
                }
                .lineLimit(1)
                if thing.isPrinting {
                    PrintingLine(thing: thing)
                    if let problem = reminders.problem(for: thing) {
                        Text(problem).font(.footnote.weight(.semibold)).foregroundStyle(Theme.ink(Theme.waiting, scheme)).fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("row-notice-problem")
                    }
                }
            }
            Spacer(minLength: 4)
            if handle { Image(systemName: "line.3.horizontal").font(.body.weight(.semibold)).foregroundStyle(Theme.ink(Theme.waiting, scheme)).accessibilityHidden(true) }
        }
        .contentShape(Rectangle())
    }
}

/// A spool, small: its disc, material, colour, how full, and where it is.
struct SpoolTile: View {
    var spool: Spool
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        VStack(spacing: 3) {
            SpoolDisc(hex: spool.colourHex)
            Text(spool.material.isEmpty ? "Spool" : spool.material).font(.subheadline.weight(.bold)).foregroundStyle(.primary).lineLimit(1).minimumScaleFactor(0.8)
            Text(spool.colourName.isEmpty ? " " : spool.colourName).font(.footnote).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8)
            LevelBars(level: spool.levelValue)
            Text(spool.levelValue.title).font(.footnote.weight(.semibold))
                .foregroundStyle(spool.levelValue == .low ? Theme.ink(Theme.wrong, scheme) : Color.primary)
            Text(spool.placeValue.title).font(.footnote).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// A print, small: its picture, name, day and grams.
struct PrintTile: View {
    var print: PrintRecord
    var height: CGFloat = 92
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            ShelfPicture(name: print.picture, symbol: "cube.fill", maxPixel: 500)
                .frame(maxWidth: .infinity).frame(height: height)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(alignment: .topTrailing) {
                    if !print.worked {
                        Image(systemName: "xmark.circle.fill").font(.system(size: 20)).foregroundStyle(.white, Theme.wrong).padding(4)
                            .accessibilityLabel("did not work")
                    }
                }
            Text(print.name).font(.footnote.weight(.semibold)).foregroundStyle(.primary).lineLimit(1)
            Text([niceDay(print.day), print.grams.map(Words.grams)].compactMap { $0 }.joined(separator: " · "))
                .font(.footnote).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8)
        }
        .contentShape(Rectangle())
    }
}
