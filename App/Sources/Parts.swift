import SwiftUI
import PrintCore

// Small pieces every screen shares.

/// A spool seen from the side: a disc in the filament's colour with a hole in the middle.
struct SpoolDisc: View {
    var hex: String
    var size: CGFloat = 52
    var body: some View {
        ZStack {
            Circle().fill(Color(hex: hex))
            Circle().strokeBorder(Color.primary.opacity(0.28), lineWidth: 1)
            Circle().fill(Theme.cardBack).frame(width: size * 0.34, height: size * 0.34)
            Circle().strokeBorder(Color.primary.opacity(0.28), lineWidth: 1).frame(width: size * 0.34, height: size * 0.34)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// How full: four small bars. One gold bar = Low.
struct LevelBars: View {
    var level: Level
    var body: some View {
        HStack(spacing: 2) {
            ForEach(0..<4, id: \.self) { i in
                RoundedRectangle(cornerRadius: 2)
                    .fill(i < level.bars ? (level == .low ? Theme.wrong : Color.primary.opacity(0.75)) : Color.primary.opacity(0.15))
                    .frame(width: 9, height: 6)
            }
        }
        .accessibilityHidden(true)
    }
}

/// A part's heading on the first page: symbol and name in the part's colour, "All 5 ›" on the right. One button.
struct PartHeader: View {
    var title: String
    var symbol: String
    var colour: Color
    var count: Int
    var id: String
    var action: () -> Void
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: symbol).font(.system(size: 20, weight: .bold))
                Text(title).font(.title3.weight(.bold))
                Spacer(minLength: 4)
                Text("All \(count)").font(.subheadline.weight(.semibold))
                Image(systemName: "chevron.right").font(.footnote.weight(.bold))
            }
            .foregroundStyle(Theme.ink(colour, scheme))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
        .accessibilityLabel("\(title), all \(count)")
    }
}

/// One line of a page with Save: a large icon, a name, and what is typed or picked.
struct FieldRow<Content: View>: View {
    var symbol: String
    var colour: Color
    var title: String
    @ViewBuilder var content: Content
    var body: some View {
        HStack(spacing: 8) {
            IconBadge(symbol: symbol, colour: colour, size: 34)
            Text(title).font(.body).foregroundStyle(.secondary).fixedSize()
            Spacer(minLength: 4)
            content
        }
    }
}

/// One fact on a print's page.
struct FactRow: View {
    var symbol: String
    var colour: Color
    var title: String
    var value: String
    var id: String
    var body: some View {
        HStack(spacing: 8) {
            IconBadge(symbol: symbol, colour: colour, size: 34)
            Text(title).font(.body).foregroundStyle(.secondary)
            Spacer(minLength: 4)
            Text(value).font(.body.weight(.semibold)).multilineTextAlignment(.trailing).accessibilityIdentifier(id)
        }
        .accessibilityElement(children: .combine)
    }
}

/// "For whom": the names typed before as buttons, and a field for a new one.
struct WhomPicker: View {
    @Binding var name: String
    var people: [String]
    var idPrefix: String
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            FieldRow(symbol: "person.fill", colour: Theme.who, title: "For whom") {
                TextField("A name", text: $name).multilineTextAlignment(.trailing).textFieldStyle(.plain)
                    .accessibilityIdentifier("\(idPrefix)-whom")
            }
            if !people.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(people.prefix(8), id: \.self) { p in
                            let chosen = name.trimmingCharacters(in: .whitespaces) == p
                            Button { name = chosen ? "" : p } label: {
                                Text(p).font(.subheadline.weight(.semibold)).padding(.horizontal, 12).frame(minHeight: 36)
                                    .foregroundStyle(chosen ? Color.white : Theme.ink(Theme.who, scheme))
                                    .background(chosen ? Theme.who : Theme.wash(Theme.who, scheme), in: Capsule())
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("\(idPrefix)-whom-\(p)")
                            .accessibilityAddTraits(chosen ? .isSelected : [])
                        }
                    }
                }
            }
        }
    }
}

/// Reads a number typed with a point or a comma.
func typedNumber(_ text: String) -> Double? {
    let t = text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
    return t.isEmpty ? nil : Double(t)
}

/// Opens a web link in the browser.
@MainActor func openLink(_ url: URL) {
    #if os(iOS)
    UIApplication.shared.open(url)
    #else
    NSWorkspace.shared.open(url)
    #endif
}

/// The sample pictures for test runs, drawn by the app itself (no picture file lives in the repository).
enum SamplePictures {
    @MainActor static func draw(into shelf: PhotoShelf) {
        for (name, look) in ShopData.samplePictures {
            let view = ZStack {
                LinearGradient(colors: [Color(hex: look.hex), Color(hex: look.hex).mix(with: .black, by: 0.35)], startPoint: .topLeading, endPoint: .bottomTrailing)
                Image(systemName: look.symbol).font(.system(size: 150, weight: .regular)).foregroundStyle(.white.opacity(0.92))
            }
            .frame(width: 600, height: 450)
            let renderer = ImageRenderer(content: view)
            renderer.scale = 1
            guard let cg = renderer.cgImage else { continue }
            let out = NSMutableData()
            guard let dest = CGImageDestinationCreateWithData(out, "public.jpeg" as CFString, 1, nil) else { continue }
            CGImageDestinationAddImage(dest, cg, nil)
            if CGImageDestinationFinalize(dest) { shelf.keepSample(out as Data, name: name) }
        }
    }
}
