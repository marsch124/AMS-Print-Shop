import SwiftUI
import PrintCore

/// One row that opens a page.
struct NavRow: View {
    var symbol: String
    var colour: Color
    var title: String
    var sub: String?
    var id: String
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            Card {
                HStack(spacing: 8) {
                    IconBadge(symbol: symbol, colour: colour, size: 34)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(title).font(.body.weight(.semibold)).foregroundStyle(.primary)
                        if let sub { Text(sub).font(.subheadline).foregroundStyle(.secondary) }
                    }
                    Spacer(minLength: 4)
                    Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }
}

/// Settings: iCloud and safety copies (grey-blue), How it works, What's new, the version.
struct SettingsScreen: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var nav: Nav
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Page {
            PartHeading(text: "iCloud", colour: Theme.storage).padding(.leading, 4)
            Card {
                VStack(alignment: .leading, spacing: Theme.gap) {
                    HStack(spacing: 8) {
                        IconBadge(symbol: "icloud.fill", colour: Theme.storage, size: 34)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(store.cloudLine).font(.body.weight(.semibold)).fixedSize(horizontal: false, vertical: true)
                                .accessibilityIdentifier("settings-cloud")
                            if let last = store.lastSynced {
                                Text("Last read \(last.formatted(date: .omitted, time: .shortened))").font(.subheadline).foregroundStyle(.secondary)
                            }
                            if store.conflictsMerged > 0 {
                                Text("\(store.conflictsMerged) copies from two devices at once were merged in.").font(.subheadline).foregroundStyle(.secondary)
                            }
                        }
                    }
                    Button { store.syncNow() } label: { Label(store.syncing ? "Syncing…" : "Sync now", systemImage: "arrow.triangle.2.circlepath") }
                        .buttonStyle(TintButtonStyle(colour: Theme.storage)).accessibilityIdentifier("settings-sync")
                }
            }
            NavRow(symbol: "lifepreserver.fill", colour: Theme.storage, title: "Safety copies (\(store.safetyCopies.count))",
                   sub: "One a day; put one back when something went wrong", id: "settings-copies") { nav.open(.copies) }

            PartHeading(text: "About", colour: Theme.storage).padding(.top, 4).padding(.leading, 4)
            NavRow(symbol: "book.fill", colour: Theme.storage, title: "How it works", sub: "The app in a minute, and Signs in this app", id: "settings-guide") { nav.open(.guide) }
            NavRow(symbol: "sparkles", colour: Theme.storage, title: "What's new", sub: "Every version, newest first", id: "settings-whatsnew") { nav.open(.whatsNew) }
            Text("AMS Print Shop \(AppVersion.text)").font(.footnote).foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .center).padding(.top, 6)
                .accessibilityIdentifier("settings-version")
        }
        .navigationTitle("Settings")
        .inlineTitle()
        .screenID("settings-screen")
    }
}

/// The safety copies: make one now, or put everything back as it was in one (after keeping a copy of now).
struct SafetyCopiesScreen: View {
    @EnvironmentObject private var store: Store
    @Environment(\.colorScheme) private var scheme
    @State private var restoreURL: URL?
    @State private var note = ""
    /// What each copy holds, read in the background (a copy may still have to come from iCloud). Missing = not read yet.
    @State private var holds: [URL: CopyInfo] = [:]
    enum CopyInfo { case holds(String), inCloud, unreadable }
    /// Raised to read the rows again (a copy asked of iCloud may have arrived).
    @State private var again = 0

    var body: some View {
        Page {
            Button { note = store.writeCopy(named: "Copy") ? "A copy was made and checked." : "The copy could not be made." } label: {
                Label("Make a copy now", systemImage: "plus")
            }
            .buttonStyle(MainButtonStyle(colour: Theme.storage)).accessibilityIdentifier("copies-make")
            if !note.isEmpty { Text(note).font(.subheadline).foregroundStyle(.secondary).padding(.leading, 4).accessibilityIdentifier("copies-note") }
            PartHeading(text: "Put back", colour: Theme.storage).padding(.top, 4).padding(.leading, 4)
            Text("Tap a copy to put everything back as it was then. A copy of how it is now is kept first.")
                .font(.footnote).foregroundStyle(.secondary).padding(.leading, 4).fixedSize(horizontal: false, vertical: true)
            ForEach(store.safetyCopies, id: \.self) { url in
                Button { restoreURL = url } label: {
                    Card {
                        HStack(spacing: 8) {
                            IconBadge(symbol: "lifepreserver.fill", colour: Theme.storage, size: 30)
                            VStack(alignment: .leading, spacing: 0) {
                                Text(url.deletingPathExtension().lastPathComponent).font(.body.weight(.semibold)).foregroundStyle(.primary)
                                switch holds[url] {
                                case .some(.holds(let line)): Text(line).font(.footnote).foregroundStyle(.secondary)
                                case .some(.inCloud): Text("Still coming from iCloud").font(.footnote).foregroundStyle(.secondary)
                                case .some(.unreadable): Text("Cannot be read").font(.footnote).foregroundStyle(Theme.warn)
                                case .none: Text("Reading …").font(.footnote).foregroundStyle(.secondary)
                                }
                            }
                            Spacer(minLength: 0)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
            if store.safetyCopies.isEmpty {
                Card { Text("None yet — the first is made with your first save of the day.").font(.subheadline).foregroundStyle(.secondary) }
            }
        }
        .navigationTitle("Safety copies")
        .inlineTitle()
        .tint(Theme.storage)
        .screenID("copies-screen")
        .onAppear { store.refreshCopies() }
        .task(id: "\(store.safetyCopies.count) \(store.safetyCopies.first?.lastPathComponent ?? "") \(again)") {
            // One copy after the other, each shown as soon as it is read; one still in iCloud is asked for, not waited for.
            for u in store.safetyCopies {
                let info = await Task.detached(priority: .userInitiated) { () -> CopyInfo in
                    guard Copies.isOnDevice(u) else { try? FileManager.default.startDownloadingUbiquitousItem(at: u); return .inCloud }
                    guard let raw = try? Data(contentsOf: u), let d = try? JSONDecoder.app.decode(ShopData.self, from: raw) else { return .unreadable }
                    return .holds("\(count(d.livePrints.count, "print")) · \(count(d.liveSpools.count, "spool")) · \(d.liveThings.count) waiting")
                }.value
                if Task.isCancelled { return }
                holds[u] = info
            }
        }
        .confirmationDialog("Put everything back as it was in this copy?", isPresented: Binding(get: { restoreURL != nil }, set: { if !$0 { restoreURL = nil } }), titleVisibility: .visible) {
            Button("Put back") {
                guard let u = restoreURL else { return }
                if !Copies.isOnDevice(u) {
                    // Asked of iCloud again, and the rows are read again in a moment.
                    try? FileManager.default.startDownloadingUbiquitousItem(at: u)
                    holds[u] = .inCloud; note = "This copy is still coming from iCloud. Try again in a moment."
                    Task { try? await Task.sleep(nanoseconds: 3_000_000_000); again += 1 }
                    return
                }
                note = store.restore(from: u) ? "Put back. A copy of before was kept." : "It could not be put back."
            }
            Button("Cancel", role: .cancel) {}
        } message: { Text("A copy of how it is now is kept first, so this can be undone.") }
    }
}
