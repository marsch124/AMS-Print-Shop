import SwiftUI
import PrintCore

/// Every spool (violet): one tap on Full, Half, Low or Empty says how much is left.
struct SpoolsScreen: View {
    @EnvironmentObject private var store: Store
    @Environment(\.colorScheme) private var scheme
    @State private var adding = false
    @State private var editing: Spool?

    var body: some View {
        let spools = store.data.liveSpools
        Page(maxWidth: 1100) {
            Button { adding = true } label: { Label("Add a spool", systemImage: "plus") }
                .buttonStyle(MainButtonStyle(colour: Theme.spools)).accessibilityIdentifier("spools-add")
                .disabled(store.needsUpdate).frame(maxWidth: 640)
            if spools.isEmpty {
                Text("No spool yet.").font(.subheadline).foregroundStyle(.secondary).padding(.leading, 4).accessibilityIdentifier("spools-empty")
            } else {
                Text("Tap how full a spool is. Tap its name to change the rest.").font(.footnote).foregroundStyle(.secondary).padding(.leading, 4)
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 320), spacing: Theme.gap, alignment: .top)], spacing: Theme.gap) {
                ForEach(spools) { s in card(s) }
            }
        }
        .navigationTitle("Spools")
        .inlineTitle()
        .tint(Theme.spools)
        .screenID("spools-screen")
        .sheet(isPresented: $adding) { SpoolSheet(spool: Spool(), isNew: true) }
        .sheet(item: $editing) { SpoolSheet(spool: $0, isNew: false) }
    }

    private func card(_ s: Spool) -> some View {
        Card(wash: Theme.spools) {
            VStack(alignment: .leading, spacing: Theme.gap) {
                Button { editing = s } label: {
                    HStack(spacing: 8) {
                        SpoolDisc(hex: s.colourHex, size: 46)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(s.title.isEmpty ? "Spool" : s.title).font(.body.weight(.bold)).foregroundStyle(.primary).lineLimit(1)
                            Text([s.makerLine, s.placeValue.title].compactMap { $0 }.joined(separator: " · ")).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                        }
                        Spacer(minLength: 4)
                        LevelBars(level: s.levelValue)
                        Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain).accessibilityIdentifier("spool-open-\(s.title)")
                HStack(spacing: 4) {
                    ForEach(Level.allCases) { l in
                        ChoiceButton(title: l.title, symbol: nil, chosen: s.levelValue == l, colour: l == .low ? Theme.wrong : Theme.spools, id: "spool-\(s.title)-\(l.rawValue)") {
                            store.setLevel(s.id, l)
                        }
                    }
                }
            }
        }
    }
}

/// A spool: material, colour, how full, brand and shop, where it is. Cancel and Save.
struct SpoolSheet: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @State var spool: Spool
    var isNew: Bool
    @State private var removing = false

    private var ok: Bool { !spool.material.trimmingCharacters(in: .whitespaces).isEmpty }

    var body: some View {
        NavigationStack {
            Page {
                Card(wash: Theme.spools) {
                    HStack(spacing: 10) {
                        SpoolDisc(hex: spool.colourHex, size: 56)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(spool.title.isEmpty ? "New spool" : spool.title).font(.title3.weight(.bold)).accessibilityIdentifier("spool-title")
                            HStack(spacing: 6) { LevelBars(level: spool.levelValue); Text(spool.levelValue.title).font(.subheadline.weight(.semibold)) }
                        }
                    }
                }
                Card {
                    VStack(alignment: .leading, spacing: Theme.gap) {
                        Text("Material").font(.subheadline.weight(.bold)).foregroundStyle(Theme.ink(Theme.spools, scheme))
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 72), spacing: Theme.gap)], spacing: Theme.gap) {
                            ForEach(Material.common, id: \.self) { m in
                                ChoiceButton(title: m, symbol: nil, chosen: spool.material == m, colour: Theme.spools, id: "spool-material-\(m)") { spool.material = m }
                            }
                        }
                        FieldRow(symbol: "cube.fill", colour: Theme.spools, title: "Material") {
                            TextField("PLA", text: $spool.material).multilineTextAlignment(.trailing).textFieldStyle(.plain).autocorrectionDisabled()
                                .accessibilityIdentifier("spool-material")
                        }
                        FieldRow(symbol: "tag.fill", colour: Theme.spools, title: "Kind") {
                            TextField("Basic, Matte, Silk …", text: $spool.line).multilineTextAlignment(.trailing).textFieldStyle(.plain)
                                .accessibilityIdentifier("spool-line")
                        }
                    }
                }
                Card {
                    VStack(alignment: .leading, spacing: Theme.gap) {
                        Text("Colour").font(.subheadline.weight(.bold)).foregroundStyle(Theme.ink(Theme.spools, scheme))
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 46), spacing: 6)], spacing: 6) {
                            ForEach(ColourName.palette, id: \.hex) { c in
                                let chosen = spool.colourHex.uppercased() == c.hex
                                Button { spool.colourHex = c.hex; spool.colourName = c.name } label: {
                                    Circle().fill(Color(hex: c.hex)).frame(width: 40, height: 40)
                                        .overlay(Circle().strokeBorder(Color.primary.opacity(0.28), lineWidth: 1))
                                        .overlay(Circle().strokeBorder(Theme.spools, lineWidth: chosen ? 3 : 0).padding(-4))
                                        .padding(4)
                                }
                                .buttonStyle(.plain).accessibilityLabel(c.name).accessibilityIdentifier("spool-colour-\(c.name)")
                                .accessibilityAddTraits(chosen ? .isSelected : [])
                            }
                        }
                        FieldRow(symbol: "paintpalette.fill", colour: Theme.spools, title: "Colour's name") {
                            TextField("Yellow", text: $spool.colourName).multilineTextAlignment(.trailing).textFieldStyle(.plain)
                                .accessibilityIdentifier("spool-colour-name")
                        }
                    }
                }
                Card {
                    VStack(alignment: .leading, spacing: Theme.gap) {
                        Text("How full").font(.subheadline.weight(.bold)).foregroundStyle(Theme.ink(Theme.spools, scheme))
                        HStack(spacing: 4) {
                            ForEach(Level.allCases) { l in
                                ChoiceButton(title: l.title, symbol: nil, chosen: spool.levelValue == l, colour: l == .low ? Theme.wrong : Theme.spools, id: "spool-level-\(l.rawValue)") { spool.level = l.rawValue }
                            }
                        }
                        Text("Where it is").font(.subheadline.weight(.bold)).foregroundStyle(Theme.ink(Theme.spools, scheme)).padding(.top, 2)
                        HStack(spacing: 4) {
                            ForEach(SpoolPlace.allCases) { pl in
                                ChoiceButton(title: pl.title, symbol: nil, chosen: spool.placeValue == pl, colour: Theme.spools, id: "spool-place-\(pl.rawValue)") { spool.place = pl.rawValue }
                            }
                        }
                        Text("Box 1 to 4 are the places in the printer's spool box.").font(.footnote).foregroundStyle(.secondary)
                    }
                }
                Card {
                    VStack(alignment: .leading, spacing: Theme.gap) {
                        FieldRow(symbol: "building.2.fill", colour: Theme.spools, title: "Brand") {
                            TextField("Who made it", text: $spool.brand).multilineTextAlignment(.trailing).textFieldStyle(.plain).accessibilityIdentifier("spool-brand")
                        }
                        FieldRow(symbol: "cart.fill", colour: Theme.spools, title: "Shop") {
                            TextField("Where you bought it", text: $spool.shop).multilineTextAlignment(.trailing).textFieldStyle(.plain).accessibilityIdentifier("spool-shop")
                        }
                        Divider()
                        Label("Note", systemImage: "note.text").font(.subheadline.weight(.bold)).foregroundStyle(Theme.ink(Theme.spools, scheme))
                        TextField("Anything to remember", text: $spool.note, axis: .vertical).lineLimit(1...5).textFieldStyle(.plain).accessibilityIdentifier("spool-note")
                    }
                }
                if !isNew {
                    Button { removing = true } label: { Label("Remove the spool", systemImage: "trash") }
                        .buttonStyle(TintButtonStyle(colour: Theme.storage)).accessibilityIdentifier("spool-remove")
                }
            }
            .navigationTitle(isNew ? "New spool" : "Spool")
            .inlineTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.accessibilityIdentifier("spool-cancel") }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }.fontWeight(.semibold).buttonStyle(.borderedProminent).tint(Theme.spools).disabled(!ok).accessibilityIdentifier("spool-save")
                }
            }
            .screenID("spool-sheet")
        }
        .tint(Theme.spools)
        .notSavedAlert()
        .macSheet(width: 500, height: 700)
        .interactiveDismissDisabled()
        .confirmationDialog("Remove \(spool.title.isEmpty ? "this spool" : spool.title)?", isPresented: $removing, titleVisibility: .visible) {
            Button("Remove", role: .destructive) { if store.removeSpool(spool.id) { dismiss() } }
            Button("Cancel", role: .cancel) {}
        } message: { Text("Prints made with it keep its name.") }
    }

    private func save() {
        Keyboard.endEditing()
        var out = spool
        out.material = spool.material.trimmingCharacters(in: .whitespaces)
        out.line = spool.line.trimmingCharacters(in: .whitespaces)
        out.colourName = spool.colourName.trimmingCharacters(in: .whitespaces)
        out.brand = spool.brand.trimmingCharacters(in: .whitespaces)
        out.shop = spool.shop.trimmingCharacters(in: .whitespaces)
        out.note = spool.note.trimmingCharacters(in: .whitespacesAndNewlines)
        if store.saveSpool(out) { dismiss() }
    }
}
