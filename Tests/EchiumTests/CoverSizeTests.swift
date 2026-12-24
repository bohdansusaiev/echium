import AppKit
import Testing
import YTMKit
@testable import Echium

/// Covers are as sharp as where they're shown.
struct CoverSizeTests {
    /// A wide picture's square was cut from too few pixels: a playlist whose cover is a video's picture was a blur.
    @Test func aWidePictureKeepsEnoughForASquare() throws {
        let wide = try #require(Covers.decode(try picture(1280, 720), maxPixels: 400, fillingSquare: true))
        #expect(wide.height == 400)
        #expect(wide.width == 711)
        let square = try #require(Covers.decode(try picture(544, 544), maxPixels: 400, fillingSquare: true))
        #expect(square.width == 400)
        let banner = try #require(Covers.decode(try picture(1600, 400), maxPixels: 400, fillingSquare: true))
        #expect(banner.width == 711)
    }

    @Test func aVideosPictureHasABigOne() throws {
        let boxed = try #require(URL(string: "https://i.ytimg.com/vi/CdrhhM3_RVU/hqdefault.jpg?sqp=a&rs=b"))
        #expect(boxed.unboxed.bigThumbnail?.absoluteString == "https://i.ytimg.com/vi/CdrhhM3_RVU/hq720.jpg")
        #expect(try #require(URL(string: "https://lh3.googleusercontent.com/a=w60-h60")).bigThumbnail == nil)
    }

    @Test func aPictureThatIsTooSmallIsAskedForBigger() throws {
        let small = Thumbnail(url: try #require(URL(string: "https://lh3.googleusercontent.com/a=w226-h226-l90-rj")),
                              width: 226, height: 226)
        #expect([small].url(atLeast: 400)?.absoluteString == "https://lh3.googleusercontent.com/a=w400-h400-l90-rj")
        #expect([small].url(atLeast: 80) == small.url)
    }

    private func picture(_ width: Int, _ height: Int) throws -> Data {
        let rep = try #require(NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height, bitsPerSample: 8, samplesPerPixel: 4,
            hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
        return try #require(rep.representation(using: .png, properties: [:]))
    }
}
