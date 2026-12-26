import SwiftUI
import PrintCore

/// "How it works": one card per part with a few one-sentence lines, then "Signs in this app".
/// The words are in PrintCore's `Guide`. (Pictures of the real screens follow in a later version.)
struct GuideView: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Page {
            Text("The app in a minute: each part in a few short lines.")
                .font(.subheadline).foregroundStyle(.secondary).padding(.horizontal, 4)
                .accessibilityIdentifier("guide-screen")
            ForEach(Guide.parts) { part in
                let colour = Color(hex: part.hex)
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        IconBadge(symbol: part.symbol, colour: colour, size: 36)
                        PartHeading(text: part.title, colour: colour)
                    }
                    ForEach(Array(part.lines.enumerated()), id: \.offset) { _, line in
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Circle().fill(Theme.ink(colour, scheme)).frame(width: 5, height: 5).offset(y: -2).accessibilityHidden(true)
                            Text(line).font(.subheadline).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.wash(colour, scheme), in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("guide-part-\(part.id)")
            }
            PartHeading(text: "Signs in this app", colour: Theme.storage).padding(.top, 6).padding(.leading, 4)
            VStack(spacing: 0) {
                ForEach(Guide.signs) { sign in
                    HStack(spacing: 10) {
                        IconBadge(symbol: sign.symbol, colour: Color(hex: sign.hex), size: 32)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(sign.name).font(.subheadline.weight(.semibold))
                            Text(sign.meaning).font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.vertical, 6).padding(.horizontal, Theme.inner)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("guide-sign-\(sign.id)")
                    if sign.id != Guide.signs.last?.id { Divider().padding(.leading, 50) }
                }
            }
            .background(Theme.cardBack, in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
            .screenID("guide-signs")
        }
        .navigationTitle("How it works")
        .inlineTitle()
    }
}

/// "What's new": every version, newest first.
struct WhatsNewView: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Page {
            ForEach(ChangeLog.entries) { entry in
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        IconBadge(symbol: "sparkles", colour: Theme.storage, size: 36)
                        VStack(alignment: .leading, spacing: 0) {
                            Text("Version \(entry.version)").font(.headline)
                            Text(entry.date).font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                    // One colour for all three: green, orange and blue mean parts of the app.
                    group("New", entry.new, Theme.storage)
                    group("Changed", entry.changed, Theme.storage)
                    group("Fixed", entry.fixed, Theme.storage)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.cardBack, in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
                .accessibilityIdentifier("whatsnew-\(entry.version)")
            }
        }
        .screenID("whatsnew-screen")
        .navigationTitle("What's new")
        .inlineTitle()
    }

    @ViewBuilder private func group(_ title: String, _ items: [String], _ colour: Color) -> some View {
        if !items.isEmpty {
            PartHeading(text: title, colour: colour).padding(.top, 4)
            ForEach(Array(items.enumerated()), id: \.offset) { _, text in
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Circle().fill(Theme.ink(colour, scheme)).frame(width: 5, height: 5).offset(y: -2).accessibilityHidden(true)
                    Text(text).font(.subheadline).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}
