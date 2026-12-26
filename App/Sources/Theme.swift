import SwiftUI
import PrintCore
#if canImport(UIKit)
import UIKit
#else
import AppKit
#endif

// The look: Apple's own grouped pages and cards, tight spacing, Apple's text sizes, a large icon in a full-colour
// square on every row. Each part has its own colour:
//   orange = waiting to be printed · violet = spools · green = printed · blue = what worked · gold = what went
//   wrong first (and "Low") · pink = for whom · plum = Settings · grey-blue = iCloud and saving.
// Red is kept for alarms only (something could not be saved or read). No teal.

extension Color {
    /// "1F9D55" → colour.
    init(hex: String) {
        var v: UInt64 = 0
        Scanner(string: hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))).scanHexInt64(&v)
        self.init(red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255, blue: Double(v & 0xFF) / 255)
    }
}

enum Theme {
    /// One colour by day, a brighter one at night.
    private static func pair(_ day: String, _ night: String) -> Color {
        #if canImport(UIKit)
        return Color(UIColor { $0.userInterfaceStyle == .dark ? UIColor(Color(hex: night)) : UIColor(Color(hex: day)) })
        #else
        return Color(NSColor(name: nil) { $0.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? NSColor(Color(hex: night)) : NSColor(Color(hex: day)) })
        #endif
    }
    static let waiting = pair(Guide.Hex.waiting, "F0922B")
    static let spools = pair(Guide.Hex.spools, "9F75F5")
    static let printed = pair(Guide.Hex.printed, "2FB868")
    static let worked = pair(Guide.Hex.worked, "5B8DEF")
    static let wrong = pair(Guide.Hex.wrong, "F2BC1B")
    static let who = pair(Guide.Hex.who, "F0679F")
    static let settings = pair(Guide.Hex.settings, "DB55BA")
    static let storage = pair(Guide.Hex.storage, "8493A8")
    /// Alarms only.
    static let warn = pair(Guide.Hex.alarm, "FF5A4E")

    /// 8 at the edges, 6 between cards, 4 inside (his rule for a first build: tight).
    static let edge: CGFloat = 8
    static let gap: CGFloat = 6
    static let inner: CGFloat = 8
    static let corner: CGFloat = 12

    static var page: Color {
        #if canImport(UIKit)
        Color(.systemGroupedBackground)
        #else
        Color(nsColor: .windowBackgroundColor)
        #endif
    }
    static var cardBack: Color {
        #if canImport(UIKit)
        Color(.secondarySystemGroupedBackground)
        #else
        Color(nsColor: .controlBackgroundColor)
        #endif
    }
    /// A card washed in a colour: a light tint by day, a deeper one at night.
    static func wash(_ c: Color, _ scheme: ColorScheme) -> Color { c.opacity(scheme == .dark ? 0.26 : 0.13) }
    /// Words in a colour on the page: brighter at night, a little deeper by day, so they stay readable.
    static func ink(_ c: Color, _ scheme: ColorScheme) -> Color { scheme == .dark ? c.mix(with: .white, by: 0.3) : c.mix(with: .black, by: 0.12) }
}

/// A large symbol in a full-colour rounded square — the start of every row.
struct IconBadge: View {
    var symbol: String
    var colour: Color
    var size: CGFloat = 34
    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.52, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(colour, in: RoundedRectangle(cornerRadius: size * 0.26, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// The main button: always full colour, full width.
struct MainButtonStyle: ButtonStyle {
    var colour: Color
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(colour.opacity(configuration.isPressed ? 0.75 : 1), in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
    }
}

/// A tinted button: the colour's wash with its words in the colour.
struct TintButtonStyle: ButtonStyle {
    var colour: Color
    var height: CGFloat = 44
    @Environment(\.colorScheme) private var scheme
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Theme.ink(colour, scheme))
            .frame(maxWidth: .infinity, minHeight: height)
            .background(Theme.wash(colour, scheme).opacity(configuration.isPressed ? 0.6 : 1), in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
    }
}

/// One of several choices side by side, all the same size: the chosen one is full colour, the others washed.
struct ChoiceButton: View {
    var title: String
    var symbol: String?
    var chosen: Bool
    var colour: Color
    var id: String
    var action: () -> Void
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if let symbol { Image(systemName: symbol).font(.system(size: 17, weight: .bold)) }
                Text(title).font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
            }
            .foregroundStyle(chosen ? Color.white : Theme.ink(colour, scheme))
            .frame(maxWidth: .infinity, minHeight: 46)
            .background(chosen ? colour : Theme.wash(colour, scheme), in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }
}

/// A small heading in the part's colour.
struct PartHeading: View {
    var text: String
    var colour: Color
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        Text(text).font(.subheadline.weight(.bold)).foregroundStyle(Theme.ink(colour, scheme))
            .frame(maxWidth: .infinity, alignment: .leading).accessibilityAddTraits(.isHeader)
    }
}

/// A white (night: dark grey) card, or one washed in its part's colour.
struct Card<Content: View>: View {
    var wash: Color?
    @Environment(\.colorScheme) private var scheme
    @ViewBuilder var content: Content
    var body: some View {
        content
            .padding(Theme.inner)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(wash.map { Theme.wash($0, scheme) } ?? Theme.cardBack, in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
    }
}

/// A line about saving or iCloud (grey-blue cloud), or an alarm (red triangle).
struct NoticeCard: View {
    var text: String
    var alarm = false
    var id = "notice"
    var body: some View {
        Card(wash: alarm ? Theme.warn : Theme.storage) {
            HStack(alignment: .top, spacing: 8) {
                IconBadge(symbol: alarm ? "exclamationmark.triangle.fill" : "icloud.fill", colour: alarm ? Theme.warn : Theme.storage, size: 30)
                Text(text).font(.subheadline).fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(id)
    }
}

/// A page: scrolling cards on the grouped background, 8 at the edges, as wide as reads well.
struct Page<Content: View>: View {
    var maxWidth: CGFloat = 640
    @ViewBuilder var content: Content
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.gap) { content }
                .padding(Theme.edge)
                .frame(maxWidth: maxWidth)
                .frame(maxWidth: .infinity)
        }
        .background(Theme.page)
    }
}

extension View {
    /// A name on a whole page or card for the screen tests. 🚨 Without `.contain` a name on a container hides
    /// every button inside it from the tests and from VoiceOver.
    func screenID(_ id: String) -> some View { accessibilityElement(children: .contain).accessibilityIdentifier(id) }
    /// A small title in the bar on iPhone and iPad (a Mac window has its own).
    func inlineTitle() -> some View {
        #if os(iOS)
        return navigationBarTitleDisplayMode(.inline)
        #else
        return self
        #endif
    }
    /// A number pad on iPhone and iPad.
    func numberPad(decimal: Bool = false) -> some View {
        #if os(iOS)
        return keyboardType(decimal ? .decimalPad : .numberPad)
        #else
        return self
        #endif
    }
    /// A sheet's size on the Mac (a sheet there is only as big as it is told).
    func macSheet(width: CGFloat = 480, height: CGFloat = 620) -> some View {
        #if os(macOS)
        return frame(minWidth: width, idealWidth: width, minHeight: height, idealHeight: height)
        #else
        return self
        #endif
    }
}

/// "1 hole" / "9 holes", "1 stroke" / "5 strokes".
func count(_ n: Int, _ one: String, _ many: String? = nil) -> String { "\(n) \(n == 1 ? one : (many ?? one + "s"))" }

/// "13 Dec 2026" from "2026-12-13".
func niceDay(_ day: String) -> String {
    guard let d = Day.date(day) else { return day }
    return d.formatted(.dateTime.day().month(.abbreviated).year())
}

/// The version shown in the app (from the build settings).
enum AppVersion {
    static var text: String {
        let i = Bundle.main.infoDictionary
        return "\(i?["CFBundleShortVersionString"] as? String ?? "?") (\(i?["CFBundleVersion"] as? String ?? "?"))"
    }
}

/// Ends typing in the field that has the cursor, so a number still being typed is handed over before a save.
enum Keyboard {
    @MainActor static func endEditing() {
        #if os(iOS)
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        #else
        NSApp.keyWindow?.makeFirstResponder(nil)
        #endif
    }
}
