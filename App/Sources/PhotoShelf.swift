import Foundation
import SwiftUI
import ImageIO
import UniformTypeIdentifiers
#if canImport(UIKit)
import UIKit
typealias PlatformImage = UIImage
#else
import AppKit
typealias PlatformImage = NSImage
#endif
import PrintCore

/// Photos of results and the print files' small pictures. Each is ONE file with a name of its own, written once
/// and never changed — so two devices can never write over each other's photo.
/// A photo is kept on this device first (a local folder, at once, also without internet) and then copied to the
/// app's iCloud folder in the background. A photo taken on another device is fetched from iCloud the first time
/// a screen asks for it, and kept on this device from then on. Nothing here ever runs on the screen's thread
/// except writing the one small local file of a photo just taken.
final class PhotoShelf: @unchecked Sendable {
    private let local: URL
    private let io = DispatchQueue(label: "com.schabbauer.AMSPrintShop.photos", qos: .utility)
    private let cache = NSCache<NSString, PlatformImage>()
    private let lock = NSLock()
    private var asked: [String: Date] = [:]

    init() {
        let fm = FileManager.default
        let root: URL
        if Store.isDemo || Store.isUITesting {
            root = fm.temporaryDirectory.appendingPathComponent("AMSPrintShop-Photos-\(UUID().uuidString)")
        } else {
            root = StoreFiles.localRoot().appendingPathComponent("Photos")
        }
        try? fm.createDirectory(at: root, withIntermediateDirectories: true)
        local = root
        cache.countLimit = 120
    }

    /// Only names this app made itself are ever used as file names.
    static func isSafe(_ name: String) -> Bool {
        !name.isEmpty && name.count <= 80 && !name.hasPrefix(".") && name.allSatisfy { $0.isLetter || $0.isNumber || $0 == "-" || $0 == "." || $0 == "_" }
    }

    /// Keeps a photo (any picture format) as a JPEG of at most 2048 points on its long side. Returns its name,
    /// nil when the bytes are no picture or could not be written.
    func keepPhoto(_ data: Data) -> String? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true,
                                        kCGImageSourceThumbnailMaxPixelSize: 2048]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        let out = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(out, UTType.jpeg.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(dest, image, [kCGImageDestinationLossyCompressionQuality: 0.8] as CFDictionary)
        guard CGImageDestinationFinalize(dest) else { return nil }
        return write(out as Data, name: "photo-" + UUID().uuidString.lowercased() + ".jpg")
    }
    /// Keeps the small picture from a print file as it is (a PNG).
    func keepPicture(_ png: Data) -> String? {
        guard CGImageSourceCreateWithData(png as CFData, nil).map({ CGImageSourceGetCount($0) > 0 }) == true, png.count < 4_000_000 else { return nil }
        return write(png, name: "plate-" + UUID().uuidString.lowercased() + ".png")
    }
    /// A picture drawn for the sample data (test runs only).
    func keepSample(_ data: Data, name: String) { _ = write(data, name: name) }

    private func write(_ data: Data, name: String) -> String? {
        let url = local.appendingPathComponent(name)
        do { try data.write(to: url, options: .atomic) } catch { return nil }
        // Read back before it counts.
        guard (try? Data(contentsOf: url))?.count == data.count else { try? FileManager.default.removeItem(at: url); return nil }
        return name
    }

    /// A photo that was picked but never saved (the page was cancelled): its local file goes again.
    func discard(_ name: String?) {
        guard let name, PhotoShelf.isSafe(name) else { return }
        cache.removeAllObjects()
        try? FileManager.default.removeItem(at: local.appendingPathComponent(name))
    }

    /// Copies photos that are only on this device into the shared folder. A photo that is already there is left alone.
    func share(_ names: [String], to shared: URL) {
        let names = names.filter(PhotoShelf.isSafe)
        guard !names.isEmpty else { return }
        io.async { [local] in
            let fm = FileManager.default
            try? fm.createDirectory(at: shared, withIntermediateDirectories: true)
            for name in names {
                let from = local.appendingPathComponent(name), to = shared.appendingPathComponent(name)
                guard fm.fileExists(atPath: from.path),
                      !fm.fileExists(atPath: shared.appendingPathComponent("." + name + ".icloud").path) else { continue }
                // Already there in full is left alone; a copy cut off half-way (the app was closed) is made again.
                let size: (URL) -> Int = { ((try? fm.attributesOfItem(atPath: $0.path))?[.size] as? NSNumber)?.intValue ?? -1 }
                if fm.fileExists(atPath: to.path), size(to) >= size(from) { continue }
                var problem: NSError?
                NSFileCoordinator().coordinate(writingItemAt: to, options: .forReplacing, error: &problem) { url in
                    // Copied under another name first, then moved: no device ever sees half a photo.
                    let part = url.deletingLastPathComponent().appendingPathComponent("part-" + name)
                    try? fm.removeItem(at: part)
                    guard (try? fm.copyItem(at: from, to: part)) != nil else { return }
                    if fm.fileExists(atPath: url.path) { try? fm.removeItem(at: url) }
                    try? fm.moveItem(at: part, to: url)
                }
            }
        }
    }

    /// The picture, sized for where it is shown. Nil when it is not on this device yet (iCloud is then asked for
    /// it; ask again later) or when it is gone.
    func image(_ name: String, shared: URL?, maxPixel: Int) async -> PlatformImage? {
        guard PhotoShelf.isSafe(name) else { return nil }
        let key = "\(name)@\(maxPixel)" as NSString
        if let hit = cache.object(forKey: key) { return hit }
        return await withCheckedContinuation { (done: CheckedContinuation<PlatformImage?, Never>) in
            io.async { [self] in
                let fm = FileManager.default
                let here = local.appendingPathComponent(name)
                if !fm.fileExists(atPath: here.path), let shared { fetch(name, from: shared, to: here) }
                guard fm.fileExists(atPath: here.path), let image = PhotoShelf.downsample(here, maxPixel: maxPixel) else { done.resume(returning: nil); return }
                cache.setObject(image, forKey: key)
                done.resume(returning: image)
            }
        }
    }

    /// Copies a photo from the shared folder to this device, when iCloud has it here; else asks iCloud for it.
    private func fetch(_ name: String, from shared: URL, to here: URL) {
        let fm = FileManager.default
        let url = shared.appendingPathComponent(name)
        let inCloud = shared.path.contains("Mobile Documents")
        if inCloud {
            let status = (try? url.resourceValues(forKeys: [.ubiquitousItemDownloadingStatusKey]))?.ubiquitousItemDownloadingStatus
            let standIn = fm.fileExists(atPath: shared.appendingPathComponent("." + name + ".icloud").path)
            if standIn || (status != nil && status != .current) {
                lock.lock()
                let last = asked[name]
                let ask = last.map { Date().timeIntervalSince($0) > 20 } ?? true
                if ask { asked[name] = Date() }
                lock.unlock()
                if ask { try? fm.startDownloadingUbiquitousItem(at: url) }
                return
            }
        }
        guard fm.fileExists(atPath: url.path) else { return }
        var problem: NSError?
        NSFileCoordinator().coordinate(readingItemAt: url, options: .withoutChanges, error: &problem) { from in
            guard let bytes = try? Data(contentsOf: from), !bytes.isEmpty else { return }
            try? bytes.write(to: here, options: .atomic)
        }
    }

    private static func downsample(_ url: URL, maxPixel: Int) -> PlatformImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary) else { return nil }
        let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true,
                                        kCGImageSourceShouldCacheImmediately: true, kCGImageSourceThumbnailMaxPixelSize: maxPixel]
        guard let cg = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        #if canImport(UIKit)
        return UIImage(cgImage: cg)
        #else
        return NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height))
        #endif
    }
}

extension Image {
    init(platform: PlatformImage) {
        #if canImport(UIKit)
        self.init(uiImage: platform)
        #else
        self.init(nsImage: platform)
        #endif
    }
}

/// A photo or a print file's picture, filling its frame; a calm stand-in while it is not on this device.
struct ShelfPicture: View {
    var name: String?
    /// The symbol shown while there is no picture.
    var symbol = "photo"
    var colour: Color = Theme.printed
    var maxPixel = 600
    /// A print file's picture is shown whole on a light ground; a photo fills its frame.
    @EnvironmentObject private var store: Store
    @Environment(\.colorScheme) private var scheme
    @State private var image: PlatformImage?
    @State private var shownName: String?
    @State private var gaveUp = false

    private var isPlate: Bool { name?.hasPrefix("plate-") == true }

    var body: some View {
        ZStack {
            if let image, shownName == name {
                if isPlate {
                    Color(white: scheme == .dark ? 0.22 : 0.93)
                    Image(platform: image).resizable().scaledToFit().padding(6)
                } else {
                    Color.clear.overlay(Image(platform: image).resizable().scaledToFill()).clipped()
                }
            } else {
                Theme.wash(colour, scheme)
                Image(systemName: name == nil || gaveUp ? symbol : "icloud.and.arrow.down")
                    .font(.system(size: 26, weight: .semibold)).foregroundStyle(Theme.ink(colour, scheme).opacity(0.7))
            }
        }
        .task(id: "\(name ?? "")#\(store.photoTick)#\(store.place?.home.path ?? "")") { await load() }
        .accessibilityHidden(true)
    }

    private func load() async {
        guard let name else { image = nil; shownName = nil; return }
        if shownName == name, image != nil { return }
        gaveUp = false
        // Asked a few times: a photo from another device takes iCloud a moment.
        for wait in [0, 2, 4, 8, 16] {
            if wait > 0 { try? await Task.sleep(nanoseconds: UInt64(wait) * 1_000_000_000) }
            if Task.isCancelled { return }
            if let got = await store.photos.image(name, shared: store.place?.photosURL, maxPixel: maxPixel) {
                image = got; shownName = name
                return
            }
        }
        // Not there after half a minute: the plain mark again, until the shared file is read the next time.
        if !Task.isCancelled { gaveUp = true }
    }
}

/// The way back to a model's file on the Mac it was picked on. Kept on that Mac only (a way to a file means
/// nothing on another device); the other devices show the file's name.
enum ThingFiles {
    private static func key(_ id: String) -> String { "thingFile." + id }
    static func remember(_ url: URL, for id: String) {
        #if os(macOS)
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        if let mark = try? url.bookmarkData(options: [.withSecurityScope, .securityScopeAllowOnlyReadAccess], includingResourceValuesForKeys: nil, relativeTo: nil) {
            UserDefaults.standard.set(mark, forKey: key(id))
        }
        #endif
    }
    static func forget(_ id: String) { UserDefaults.standard.removeObject(forKey: key(id)) }
    static func has(_ id: String) -> Bool { UserDefaults.standard.data(forKey: key(id)) != nil }
    /// Shows the file in the Finder. False when it is no longer where it was.
    @MainActor static func show(_ id: String) -> Bool {
        #if os(macOS)
        guard let mark = UserDefaults.standard.data(forKey: key(id)) else { return false }
        var stale = false
        guard let url = try? URL(resolvingBookmarkData: mark, options: [.withSecurityScope], relativeTo: nil, bookmarkDataIsStale: &stale) else { return false }
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        guard FileManager.default.fileExists(atPath: url.path) else { return false }
        NSWorkspace.shared.activateFileViewerSelecting([url])
        return true
        #else
        return false
        #endif
    }
}
