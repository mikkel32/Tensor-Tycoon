import AppKit
import ImageIO
import SwiftUI

/// Loads the bundled Wikimedia Commons photos (see ImageCredits) from the app bundle,
/// falling back to the source tree when running from `swift run` / Xcode.
///
/// Memory: every photo is decoded through ImageIO at the size it is shown at (`Photo` measures its
/// frame), never larger than 2400 px. Large decodes (heroes, banners) live in an `NSCache` with a byte
/// budget, so the cache evicts instead of growing with every screen visited. Small thumbnails (lists,
/// cards, credits) are cheap and kept in their own, larger-count cache.
@MainActor
enum ImageLibrary {
    /// Decode sizes (longest side, in pixels). A request is rounded up to the next bucket so a
    /// screen with many slightly different frame sizes still shares one decode per photo.
    enum Size: Int, CaseIterable, Sendable {
        /// Credits rows, tiny list icons.
        case icon = 192
        /// Cards and list rows.
        case card = 560
        /// Wide banners, sheets, heroes and full-width cards.
        case banner = 1200
        /// Full-resolution copy (2400 px) when explicitly requested.
        case full = 2400
    }

    /// Byte budget for the banner/full-size cache (decoded RGBA).
    static let largeCacheBytes = 256 * 1024 * 1024
    /// Byte budget for icon and card thumbnails.
    static let smallCacheBytes = 128 * 1024 * 1024

    private static let large: NSCache<NSString, NSImage> = {
        let c = NSCache<NSString, NSImage>()
        c.totalCostLimit = largeCacheBytes
        c.name = "TensorTycoon.photos.large"
        return c
    }()

    private static let small: NSCache<NSString, NSImage> = {
        let c = NSCache<NSString, NSImage>()
        c.totalCostLimit = smallCacheBytes
        c.name = "TensorTycoon.photos.small"
        return c
    }()

    private static var missing: Set<String> = []
    private static var inFlight: [String: Task<CGImage?, Never>] = [:]

    /// Bounded background queue so fast scrolling through photo grids never saturates Swift's cooperative pool.
    nonisolated private static let decodeQueue: OperationQueue = {
        let q = OperationQueue()
        q.name = "TensorTycoon.imageDecode"
        q.qualityOfService = .userInitiated
        q.maxConcurrentOperationCount = 4
        return q
    }()

    /// Pre-indexed file URLs (`key -> URL`), scanned once lazily off the hot render path.
    nonisolated private static let fileIndex: [String: URL] = {
        var dirs: [URL] = []
        if let res = Bundle.main.resourceURL {
            dirs.append(res.appendingPathComponent("Images", isDirectory: true))
        }
        // Source tree: <root>/Sources/TensorTycoon/Util/Images.swift -> <root>/Resources/Images
        let src = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Resources/Images", isDirectory: true)
        dirs.append(src)
        var map: [String: URL] = [:]
        let fm = FileManager.default
        for dir in dirs {
            guard let items = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) else { continue }
            for u in items {
                let ext = u.pathExtension.lowercased()
                guard ext == "jpg" || ext == "png" else { continue }
                let key = u.deletingPathExtension().lastPathComponent
                if map[key] == nil { map[key] = u }
            }
        }
        return map
    }()

    nonisolated private static func predecodedBitmap(_ cg: CGImage) -> CGImage {
        let width = cg.width
        let height = cg.height
        guard width > 0, height > 0 else { return cg }
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        // Already in native premultiplied BGRA8888 sRGB — skip redundant redraw.
        if cg.bitsPerComponent == 8,
           cg.bitsPerPixel == 32,
           cg.bitmapInfo.rawValue == bitmapInfo,
           cg.colorSpace?.name == CGColorSpace.sRGB {
            return cg
        }
        guard let ctx = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: bitmapInfo
        ) else {
            return cg
        }
        ctx.interpolationQuality = .medium
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: width, height: height))
        return ctx.makeImage() ?? cg
    }

    nonisolated private static func decodeCG(_ key: String, size: Size) -> CGImage? {
        let srcOpts: [CFString: Any] = [kCGImageSourceShouldCache: false]
        guard let u = fileIndex[key], let src = CGImageSourceCreateWithURL(u as CFURL, srcOpts as CFDictionary) else { return nil }
        let opts: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: size.rawValue,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
        ]
        guard let thumb = CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary) else { return nil }
        return predecodedBitmap(thumb)
    }

    private static func cache(for size: Size) -> NSCache<NSString, NSImage> {
        size.rawValue <= Size.card.rawValue ? small : large
    }

    private struct CacheID: Hashable {
        let key: String
        let size: Size
    }

    private struct TooltipKey: Hashable {
        let key: String?
        let illustrative: Bool
        let prefix: String
    }

    private static var nsKeyCache: [CacheID: NSString] = [:]
    private static var tooltipCache: [TooltipKey: String] = [:]
    private static var illustrativeLabelCache: [String: String] = [:]

    private static func nsCacheKey(_ key: String, size: Size) -> NSString {
        let id = CacheID(key: key, size: size)
        if let existing = nsKeyCache[id] { return existing }
        let created = "\(key)@\(size.rawValue)" as NSString
        nsKeyCache[id] = created
        return created
    }

    /// Fast O(1) memory cache lookup — never hits disk or decodes on the main thread.
    static func cached(_ key: String, size: Size) -> NSImage? {
        cache(for: size).object(forKey: nsCacheKey(key, size: size))
    }

    /// Asynchronous off-main-thread decode with deduplication, cached on `@MainActor`.
    static func load(_ key: String, size: Size) async -> NSImage? {
        let nsKey = nsCacheKey(key, size: size)
        let rawKey = nsKey as String
        let targetCache = cache(for: size)
        if let img = targetCache.object(forKey: nsKey) { return img }
        if missing.contains(key) { return nil }
        let task: Task<CGImage?, Never>
        if let existing = inFlight[rawKey] {
            task = existing
        } else {
            let t = Task<CGImage?, Never> {
                await withCheckedContinuation { continuation in
                    Self.decodeQueue.addOperation {
                        continuation.resume(returning: Self.decodeCG(key, size: size))
                    }
                }
            }
            inFlight[rawKey] = t
            task = t
        }
        let cg = await task.value
        inFlight.removeValue(forKey: rawKey)
        if let img = targetCache.object(forKey: nsKey) { return img }
        guard let cg else {
            missing.insert(key)
            return nil
        }
        let img = NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height))
        targetCache.setObject(img, forKey: nsKey, cost: cg.bytesPerRow * cg.height)
        return img
    }

    /// Synchronous decode (kept for offscreen/CLI tools and tests; interactive views use `cached`/`load`).
    static func image(_ key: String, size: Size) -> NSImage? {
        let cacheKey = nsCacheKey(key, size: size)
        let targetCache = cache(for: size)
        if let img = targetCache.object(forKey: cacheKey) { return img }
        if missing.contains(key) { return nil }
        guard let cg = decodeCG(key, size: size) else {
            missing.insert(key)
            return nil
        }
        let img = NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height))
        targetCache.setObject(img, forKey: cacheKey, cost: cg.bytesPerRow * cg.height)
        return img
    }

    /// A large copy for heroes (≤ 2400 px), held in the evicting cache.
    static func image(_ key: String) -> NSImage? { image(key, size: .full) }

    /// A downsampled copy (longest side ≈ 560 px) for cards and lists.
    static func thumbnail(_ key: String) -> NSImage? { image(key, size: .card) }

    /// The smallest bucket that still looks sharp when the photo's longest laid-out side is `points` long on a
    /// Retina screen.
    static func size(forPoints points: CGFloat) -> Size {
        let px = Int((points * 2).rounded(.up))
        return Size.allCases.first { $0.rawValue >= px } ?? .full
    }

    static func credit(_ key: String) -> ImageCredit? { ImageCredits.byID[key] }

    /// Memoized VoiceOver label for a photo so body re-evaluations skip dictionary lookups and string formatting.
    static func accessibilityLabel(_ key: String, illustrative: Bool) -> String {
        if !illustrative { return ImageCredits.byID[key]?.subject ?? "Photo" }
        if let cached = illustrativeLabelCache[key] { return cached }
        let label = "Illustrative photo: \(ImageCredits.byID[key]?.subject ?? "Photo")"
        illustrativeLabelCache[key] = label
        return label
    }

    /// The tooltip for a photo: what it really shows, who took it and the licence. `illustrative` says it stands in
    /// for something else; `prefix` is put in front (e.g. why an accelerator's photo is a stand-in). Built here, not in
    /// view expressions, so SwiftUI's `.help` overloads stay cheap to type-check.
    static func tooltip(_ key: String?, illustrative: Bool = false, prefix: String = "") -> String {
        let tk = TooltipKey(key: key, illustrative: illustrative, prefix: prefix)
        if let cached = tooltipCache[tk] { return cached }
        var t = prefix
        guard let key, let c = credit(key) else {
            if illustrative && t.isEmpty { t = "Illustrative photo" }
            tooltipCache[tk] = t
            return t
        }
        if !t.isEmpty { t += " " }
        t += illustrative ? "Illustrative photo — actually shows: " : "Photo: "
        t += c.subject
        t += " · " + c.author + " · " + c.license + " · Wikimedia Commons"
        tooltipCache[tk] = t
        return t
    }

    /// The full attribution for a credit line's tooltip, with how the bundled copy was edited.
    static func attributionTooltip(_ c: ImageCredit) -> String {
        var t = c.subject + ". " + c.attribution
        if c.modified != "none" { t += " · " + c.modified.capitalizedFirst }
        return t
    }

    /// Drops every decoded photo (e.g. on a memory warning or after leaving a photo-heavy screen).
    static func purge() {
        large.removeAllObjects()
        small.removeAllObjects()
    }

    private static var prewarmTask: Task<Void, Never>? = nil

    /// Pre-decodes core hero banners at low priority so switching to major tabs hits warm cache on frame 0.
    static func prewarm(_ keys: [(String, Size)]) {
        prewarmTask?.cancel()
        prewarmTask = Task(priority: .utility) {
            for (key, size) in keys {
                if Task.isCancelled { break }
                if cached(key, size: size) != nil { continue }
                _ = await load(key, size: size)
            }
        }
    }
}

/// A bundled photo that fills its frame, with zero main-thread decoding stutter: cached copies draw synchronously on
/// frame 0, while uncached ones decode asynchronously on a background thread and swap in smoothly.
struct Photo: View {
    let key: String
    var contentMode: ContentMode = .fill
    var thumb = true
    var size: ImageLibrary.Size? = nil
    var illustrative = false

    private struct LoadKey: Hashable {
        let key: String
        let size: ImageLibrary.Size
    }

    @State private var loaded: NSImage? = nil
    @State private var loadedKey: LoadKey? = nil

    private var bucket: ImageLibrary.Size {
        size ?? (thumb ? .card : .banner)
    }

    var body: some View {
        if illustrative || contentMode == .fill {
            Color.clear
                .overlay { decoded }
                .clipped()
                .illustrativePhoto(illustrative, key: key)
        } else {
            decoded
        }
    }

    @ViewBuilder private var decoded: some View {
        let currentKey = LoadKey(key: key, size: bucket)
        let img = ImageLibrary.cached(key, size: bucket) ?? (loadedKey == currentKey ? loaded : nil)
        if let img {
            Image(nsImage: img)
                .resizable()
                .interpolation(.medium)
                .aspectRatio(contentMode: contentMode)
                .accessibilityLabel(ImageLibrary.accessibilityLabel(key, illustrative: illustrative))
        } else {
            LinearGradient(colors: [.indigo.opacity(0.28), .cyan.opacity(0.16)], startPoint: .topLeading, endPoint: .bottomTrailing)
                .task(id: currentKey) {
                    let result = await ImageLibrary.load(key, size: currentKey.size)
                    guard !Task.isCancelled else { return }
                    loaded = result
                    loadedKey = currentKey
                }
        }
    }
}

/// A caption pinned to a corner of a photo (bottom-leading unless the photo already has text there).
/// Pass `compact: true` for small thumbnails to avoid multi-pass layout work during scrolling.
struct PhotoCaptionBadge: View {
    let text: String
    let short: String
    var symbol = "photo"
    var accessibility: String
    var alignment: Alignment = .bottomLeading
    var compact: Bool = false

    var body: some View {
        Group {
            if compact {
                Image(systemName: symbol)
                    .font(.system(size: 8, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(3)
                    .background(.black.opacity(0.62), in: .circle)
                    .padding(3)
            } else {
                PhotoPill(text: text, symbol: symbol)
                    .padding(6)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: alignment)
        .allowsHitTesting(false)
        .accessibilityElement()
        .accessibilityLabel(accessibility)
    }
}

/// The "Illustrative photo" pill used wherever a real photo stands in for something that isn't
/// what the photo shows. Kept here so every screen labels such photos the same way.
struct IllustrativePill: View {
    var alignment: Alignment = .bottomLeading

    var body: some View {
        PhotoCaptionBadge(text: "Illustrative photo", short: "Illustrative", accessibility: "Illustrative photo, not the actual item",
                          alignment: alignment)
    }
}

extension View {
    /// Overlays the "Illustrative photo" pill (bottom-leading, or `alignment` when the photo carries its own caption
    /// there) and a tooltip naming the photo's real subject and credit when `on` is true; does nothing otherwise.
    @MainActor @ViewBuilder
    func illustrativePhoto(_ on: Bool, key: String? = nil, alignment: Alignment = .bottomLeading) -> some View {
        if on {
            self
                .overlay { IllustrativePill(alignment: alignment) }
                .help(ImageLibrary.tooltip(key, illustrative: true))
        } else {
            self
        }
    }

    /// Overlays an accelerator photo's caption ("Similar hardware" or "Illustrative", sized to the photo like
    /// `PhotoCaptionBadge`) and a tooltip saying why and what the photo really shows. Does nothing when the
    /// photo is of the chip itself. Apply it after the photo's frame and clip.
    @MainActor @ViewBuilder
    func acceleratorPhotoLabel(_ accel: Accelerator?, alignment: Alignment = .bottomLeading) -> some View {
        if let accel, let l = accel.photoLabel {
            self
                .overlay {
                    PhotoCaptionBadge(text: l.text, short: l.short, symbol: l.symbol, accessibility: "\(l.text) photo", alignment: alignment)
                }
                .help(ImageLibrary.tooltip(accel.image, illustrative: true, prefix: l.help))
        } else {
            self
        }
    }
}
