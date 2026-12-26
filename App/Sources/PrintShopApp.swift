import SwiftUI
import PrintCore

@main
struct PrintShopApp: App {
    @StateObject private var store = Store()
    @StateObject private var nav = Nav()
    @StateObject private var intake = Intake()
    @StateObject private var reminders = Reminders()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store).environmentObject(nav).environmentObject(intake).environmentObject(reminders)
                .modifier(TestLook())
                #if os(macOS)
                // A file opened with the app goes to the window that is there, never to a second one.
                .handlesExternalEvents(preferring: ["*"], allowing: ["*"])
                .frame(minWidth: 420, minHeight: 560)
                #endif
        }
        #if os(macOS)
        .defaultSize(width: 980, height: 760)
        // One window: the app keeps one place (which screen, which page with Save is open) for itself, so a
        // second window would only mirror the first — and an alert could show in the wrong one.
        .commands { CommandGroup(replacing: .newItem) { } }
        #endif
    }
}

/// `-look dark` / `-look light` force the look for pictures (simulators turn dark by themselves after sunset).
private struct TestLook: ViewModifier {
    private static let forced: ColorScheme? = {
        let v = LaunchArg.value("-look")
        return v == "dark" ? .dark : v == "light" ? .light : nil
    }()
    func body(content: Content) -> some View { content.preferredColorScheme(TestLook.forced) }
}

/// `-sheet thing|spool|print|newprint` opens that sheet on the page shown (pictures).
enum PictureArgs {
    static let sheet: String? = LaunchArg.value("-sheet")
}

/// The value of a launch argument, written `-open hole` (simulators) or `-open:hole` (the Mac).
/// On the Mac a bare word after an argument is taken for a file to open, and the app then shows no window
/// at all — so Mac pictures use the joined form.
/// "Not saved": a change that could not be kept. On the main window and on every page with Save — an alert on
/// the window behind never shows over an open sheet, so each sheet carries its own.
private struct NotSavedAlert: ViewModifier {
    let onSheet: Bool
    @EnvironmentObject private var store: Store
    func body(content: Content) -> some View {
        content.alert("Not saved", isPresented: Binding(get: { store.notSaved != nil && store.sheetsOpen == (onSheet ? 1 : 0) },
                                                         set: { if !$0 { store.notSaved = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(store.notSaved ?? "") }
        .onAppear { if onSheet { store.sheetsOpen += 1 } }
        .onDisappear { if onSheet { store.sheetsOpen = max(0, store.sheetsOpen - 1) } }
    }
}
extension View {
    func notSavedAlert(onSheet: Bool = true) -> some View { modifier(NotSavedAlert(onSheet: onSheet)) }
}

enum LaunchArg {
    static func value(_ name: String) -> String? {
        let a = ProcessInfo.processInfo.arguments
        if let joined = a.first(where: { $0.hasPrefix(name + ":") }) { return String(joined.dropFirst(name.count + 1)) }
        guard let i = a.firstIndex(of: name), i + 1 < a.count else { return nil }
        return a[i + 1]
    }
}

/// Every page behind the first one.
enum Route: Hashable {
    case waiting, spools, printed, print(String)
    case settings, guide, whatsNew, copies
}

/// Where the app is: the pages on top of the first screen.
@MainActor
final class Nav: ObservableObject {
    @Published var path: [Route] = []
    func open(_ r: Route) { path.append(r) }
    /// Replaces the page on top (the hole screen becomes "Your round" when the round is finished).
    func replaceTop(with r: Route) {
        if !path.isEmpty { path.removeLast() }
        path.append(r)
    }
    func back() { if !path.isEmpty { path.removeLast() } }
    func home() { path = [] }
}

struct RootView: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var nav: Nav
    @EnvironmentObject private var intake: Intake
    @EnvironmentObject private var reminders: Reminders
    @Environment(\.scenePhase) private var phase
    @State private var opened = false

    var body: some View {
        NavigationStack(path: $nav.path) {
            HomeScreen()
                .navigationDestination(for: Route.self) { route in
                    switch route {
                    case .waiting: WaitingScreen()
                    case .spools: SpoolsScreen()
                    case .printed: PrintedScreen()
                    case .print(let id): PrintScreen(printID: id)
                    case .settings: SettingsScreen()
                    case .guide: GuideView()
                    case .whatsNew: WhatsNewView()
                    case .copies: SafetyCopiesScreen()
                    }
                }
        }
        .tint(Theme.printed)
        .notSavedAlert(onSheet: false)
        .modifier(IntakeViews())
        .onAppear { store.firstScreenShown(); openForPictures() }
        // The print-done notices on this device follow the waiting list, whichever device started the print.
        .onReceive(store.$data.map(\.liveThings).removeDuplicates()) { reminders.follow($0, listRead: store.hasReadSharedFile) }
        .onChange(of: phase) { _, new in
            if new == .active { store.cameToFront(); reminders.follow(store.data.liveThings, listRead: store.hasReadSharedFile) }
            else {
                store.flush()
                if new == .background { store.wentToBack() }
            }
        }
    }

    /// `-open waiting|spools|printed|print|failed|settings|guide|whatsnew|copies`: opens on that page (pictures and screen tests).
    private func openForPictures() {
        guard !opened else { return }
        opened = true
        guard store.isTestRun else { return }
        SamplePictures.draw(into: store.photos)
        if PictureArgs.sheet == "newprint" { intake.sample(store: store) }
        guard let page = LaunchArg.value("-open") else { return }
        let prints = store.data.livePrints
        switch page {
        case "waiting": nav.path = [.waiting]
        case "spools": nav.path = [.spools]
        case "printed": nav.path = [.printed]
        case "print": if let p = prints.first { nav.path = [.printed, .print(p.id)] }
        case "failed": if let p = prints.first(where: { !$0.worked }) { nav.path = [.printed, .print(p.id)] }
        case "settings": nav.path = [.settings]
        case "guide": nav.path = [.settings, .guide]
        case "whatsnew": nav.path = [.settings, .whatsNew]
        case "copies": nav.path = [.settings, .copies]
        default: break
        }
    }
}
