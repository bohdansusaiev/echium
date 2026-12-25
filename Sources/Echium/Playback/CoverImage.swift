import Foundation
import ImageIO
import Synchronization

extension URL {
    /// The picture here at most `maxPixels` across, whatever size and kind it came as, decoded now: for
    /// `Covers`, Now Playing and the widgets. YouTube answers a missing picture with a grey placeholder and a 404:
    /// not a cover.
    nonisolated func coverImage(maxPixels: Int, fillingSquare: Bool = false) async -> CGImage? {
        guard let (data, response) = try? await URLSession.shared.data(from: self),
              (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return Covers.decode(data, maxPixels: maxPixels, fillingSquare: fillingSquare)
    }

    /// A video's 1280×720 picture, for its 320×180 one: a square cut from that is only 180 across, a blur on a card.
    /// Old videos haven't got it.
    nonisolated var bigThumbnail: URL? {
        guard host == "i.ytimg.com", lastPathComponent == "mqdefault.jpg" else { return nil }
        return deletingLastPathComponent().appending(path: "hq720.jpg")
    }
}

/// Every cover `ArtworkView` shows, decoded once, off the main thread. Handed to SwiftUI as a JPEG (as
/// `AsyncImage` does), a cover was decoded on the main thread each time it was drawn at a new size: while the
/// window resized into full screen, every cover on screen again, stalling it 0.3 s at a time.
enum Covers {
    /// How large a view needs its cover, in pixels. A few sizes, so that views share them; a picture that's smaller
    /// keeps its size.
    enum Size: Int {
        /// A row's, up to 48 pt.
        case row = 96
        /// A card's or a page's head's.
        case card = 400
        /// Now Playing's (`artwork(size: 1200)`) and banners.
        case full = 1200
    }

    private final class Key: NSObject, Sendable {
        let url: URL
        let size: Size

        init(_ url: URL, _ size: Size) { (self.url, self.size) = (url, size) }

        override var hash: Int { url.hashValue ^ size.rawValue }
        override func isEqual(_ other: Any?) -> Bool {
            (other as? Key).map { $0.url == url && $0.size == size } ?? false
        }
    }

    // NSCache is thread-safe; it also lets covers go when memory runs short.
    nonisolated(unsafe) private static let cache: NSCache<Key, CGImage> = {
        let cache = NSCache<Key, CGImage>()
        cache.totalCostLimit = 32 << 20
        return cache
    }()
    /// Covers on their way, so the views showing the same one (the bar, the window's wash, a video card's two
    /// layers) share one download and decode.
    private static let loading = Mutex<[Key: Task<CGImage?, Never>]>([:])

    static func cached(_ url: URL, _ size: Size = .full) -> CGImage? { cache.object(forKey: Key(url, size)) }

    static func image(for url: URL, _ size: Size = .full) async -> CGImage? {
        if let image = cached(url, size) { return image }
        let key = Key(url, size)
        let task = loading.withLock { loading in
            if let task = loading[key] { return task }
            let task = Task { await load(key) }
            loading[key] = task
            return task
        }
        return await task.value
    }

    /// `fillingSquare`: a wide picture keeps `maxPixels` of its height, as a square cover cut from it needs.
    static func decode(_ data: Data, maxPixels: Int, fillingSquare: Bool) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        var longest = maxPixels
        if fillingSquare, let about = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
           let width = about[kCGImagePropertyPixelWidth] as? Int,
           let height = about[kCGImagePropertyPixelHeight] as? Int,
           min(width, height) > 0 {
            // At most a video's shape: a banner is never cut to a square.
            longest = Int(Double(maxPixels) * min(16.0 / 9, Double(max(width, height)) / Double(min(width, height))))
        }
        let options = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                       kCGImageSourceShouldCacheImmediately: true,
                       kCGImageSourceThumbnailMaxPixelSize: longest] as CFDictionary
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options)
    }

    /// The picture in the display's own colours and pixel order, which Core Animation draws from as it is. Any other it
    /// first converts, and keeps two more copies as large for as long as it shows. On a second display with other
    /// colours it converts these too: they look the same, at the old price.
    static func asDisplayed(_ image: CGImage) -> CGImage {
        let isOpaque = [.none, .noneSkipFirst, .noneSkipLast].contains(image.alphaInfo)
        let alpha = isOpaque ? CGImageAlphaInfo.noneSkipFirst : .premultipliedFirst
        guard let context = CGContext(data: nil, width: image.width, height: image.height, bitsPerComponent: 8,
                                      bytesPerRow: 0, space: CGDisplayCopyColorSpace(CGMainDisplayID()),
                                      bitmapInfo: alpha.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)
        else { return image }
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        return context.makeImage() ?? image
    }

    private static func load(_ key: Key) async -> CGImage? {
        var image: CGImage?
        if key.size == .card, let big = key.url.bigThumbnail {
            image = await big.coverImage(maxPixels: key.size.rawValue, fillingSquare: true)
        }
        if image == nil {
            image = await key.url.coverImage(maxPixels: key.size.rawValue, fillingSquare: key.size != .full)
        }
        image = image.map(asDisplayed)
        if let image { cache.setObject(image, forKey: key, cost: image.bytesPerRow * image.height) }
        loading.withLock { $0[key] = nil }
        return image
    }

    /// Nothing of Echium shows: what's in view keeps its covers, the rest are read from disk when they're next needed.
    static func letGo() { cache.removeAllObjects() }
}
