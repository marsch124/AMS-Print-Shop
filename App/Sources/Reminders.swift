import SwiftUI
import UserNotifications
import PrintCore

/// The print-done reminder: one notice per thing that is printing, at the moment it should be finished.
/// The notices on this device always follow the list: a thing started on another device gets its notice here too
/// (if notices are allowed here), and a print that is stopped, saved or removed loses its notice.
/// A test run never asks for permission and never sets a notice.
@MainActor
final class Reminders: NSObject, ObservableObject, UNUserNotificationCenterDelegate {
    enum Allowed { case unknown, yes, no }
    /// Whether this device may show notices.
    @Published private(set) var allowed: Allowed = .unknown
    /// The notices the system did not take, by notice id, in plain words.
    @Published private var problems: [String: String] = [:]
    func problem(for thing: Thing) -> String? { problems[Reminders.prefix + thing.id] }
    private let testRun = Store.isDemo || Store.isUITesting
    private static let prefix = "print-done-"
    private var wanted: [String: (title: String, at: Date)] = [:]
    private var printing: Set<String> = []
    private var clearShown = false
    private var working = false
    private var again = false

    override init() {
        super.init()
        guard !testRun else { allowed = .yes; return }
        UNUserNotificationCenter.current().delegate = self
        Task { await refresh() }
    }

    func refresh() async {
        guard !testRun else { return }
        let s = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
        let now: Allowed = s == .notDetermined ? .unknown : (s == .denied ? .no : .yes)
        if allowed != now { allowed = now }
    }

    /// Asks once (the system's own question). True when notices may be shown.
    func ask() async -> Bool {
        guard !testRun else { return true }
        await refresh()
        if allowed == .unknown {
            _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
            await refresh()
        }
        return allowed == .yes
    }

    /// Makes this device's notices match the things that are printing.
    func follow(_ things: [Thing], listRead: Bool = true) {
        guard !testRun else { return }
        let now = Date()
        var want: [String: (title: String, at: Date)] = [:]
        for t in things { if let at = t.doneAt, at > now { want[Reminders.prefix + t.id] = (t.name, at) } }
        wanted = want
        // A notice that has already come goes from the list of notices once its thing no longer prints.
        // (Not before the shared list has been read: a device that starts empty knows nothing yet.)
        printing = Set(things.filter(\.isPrinting).map { Reminders.prefix + $0.id })
        clearShown = listRead
        if working { again = true; return }
        working = true
        Task {
            repeat {
                again = false
                await apply(wanted)
            } while again
            working = false
        }
    }

    /// Taking notices away WAITS for the system's notification service: never on the screen's thread.
    private static let line = DispatchQueue(label: "com.schabbauer.AMSPrintShop.notices", qos: .utility)
    private func offScreen(_ work: @escaping @Sendable () -> Void) async {
        await withCheckedContinuation { done in Reminders.line.async { work(); done.resume() } }
    }

    private func apply(_ want: [String: (title: String, at: Date)]) async {
        let center = UNUserNotificationCenter.current()
        await refresh()
        let pending = await center.pendingNotificationRequests().filter { $0.identifier.hasPrefix(Reminders.prefix) }
        var keep: Set<String> = []
        var drop: [String] = []
        for r in pending {
            let at = (r.content.userInfo["at"] as? Double).map { Date(timeIntervalSince1970: $0) }
            if let w = want[r.identifier], allowed == .yes, let at, abs(at.timeIntervalSince(w.at)) < 1, r.content.title == Reminders.title(w.title) { keep.insert(r.identifier) }
            else { drop.append(r.identifier) }
        }
        // A notice whose time or name changed is only replaced below (same id), never taken away first.
        let gone = drop.filter { id in allowed != .yes || (want[id]?.at.timeIntervalSinceNow ?? 0) <= 1 }
        if !gone.isEmpty { await offScreen { center.removePendingNotificationRequests(withIdentifiers: gone) } }
        var failed: [String: String] = [:]
        for (id, w) in want where allowed == .yes && !keep.contains(id) {
            let wait = w.at.timeIntervalSinceNow
            guard wait > 1 else { continue }
            let c = UNMutableNotificationContent()
            c.title = Reminders.title(w.title)
            c.body = "Take a photo and note how it went."
            c.sound = .default
            c.userInfo = ["at": w.at.timeIntervalSince1970]
            do { try await center.add(UNNotificationRequest(identifier: id, content: c, trigger: UNTimeIntervalNotificationTrigger(timeInterval: wait, repeats: false))) }
            catch { failed[id] = "The notice could not be set on this \(Device.word): \(error.localizedDescription)" }
        }
        if problems != failed { problems = failed }
        guard clearShown else { return }
        let still = printing
        let shown = await center.deliveredNotifications().map(\.request.identifier).filter { $0.hasPrefix(Reminders.prefix) && !still.contains($0) }
        if !shown.isEmpty { await offScreen { center.removeDeliveredNotifications(withIdentifiers: shown) } }
    }

    private static func title(_ name: String) -> String { "\(name) should be finished" }

    /// The app is in front: the notice still shows.
    /// 🚨 Keep the form WITH a completion handler, answered on the screen's thread: the `async` form may answer from
    /// another thread, and iOS stops the app for that.
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                            withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        DispatchQueue.main.async { completionHandler([.banner, .list, .sound]) }
    }
}

/// "14:35" today, "tomorrow 02:10", "Mon 02:10" — the moment a print should be finished.
func niceMoment(_ date: Date, now: Date = Date(), calendar: Calendar = .current) -> String {
    let time = date.formatted(date: .omitted, time: .shortened)
    if calendar.isDate(date, inSameDayAs: now) { return time }
    if let t = calendar.date(byAdding: .day, value: 1, to: now), calendar.isDate(date, inSameDayAs: t) { return "tomorrow \(time)" }
    if let y = calendar.date(byAdding: .day, value: -1, to: now), calendar.isDate(date, inSameDayAs: y) { return "yesterday \(time)" }
    return date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)) + " " + time
}

/// The line under a thing that is printing.
struct PrintingLine: View {
    var thing: Thing
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        // Redrawn each minute, so "should be finished" appears by itself.
        TimelineView(.periodic(from: .now, by: 30)) { context in
            Label(PrintingLine.words(thing, now: context.date), systemImage: "timer")
                .font(.footnote.weight(.semibold)).foregroundStyle(Theme.ink(Theme.waiting, scheme)).lineLimit(1).minimumScaleFactor(0.8)
        }
        .accessibilityIdentifier("printing-\(thing.name)")
    }
    static func words(_ t: Thing, now: Date) -> String {
        guard let done = t.doneAt else { return "Printing" }
        return done > now ? "Printing · done about \(niceMoment(done, now: now))" : "Should be finished since \(niceMoment(done, now: now))"
    }
}
