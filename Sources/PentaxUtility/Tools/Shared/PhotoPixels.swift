import CoreGraphics
import CoreImage
import Foundation
import ImageIO
import ImageKit

/// 8-bit RGBA pixels, top row first.
struct PhotoPixelData: Sendable {
    let width: Int
    let height: Int
    let rgba: [UInt8]

    /// Brightness of each pixel, 0 to 255.
    var luma: [UInt8] {
        var out = [UInt8](repeating: 0, count: width * height)
        rgba.withUnsafeBufferPointer { p in
            for i in 0..<(width * height) {
                let r = Int(p[4 * i]), g = Int(p[4 * i + 1]), b = Int(p[4 * i + 2])
                out[i] = UInt8((299 * r + 587 * g + 114 * b) / 1000)
            }
        }
        return out
    }
}

/// What the measuring tools need to know about a photo besides its pixels.
struct PhotoFacts: Sendable {
    var model: String?
    var exposure: String?
    var iso: Int?
    var temperature: Int?
    /// The shutter count from the Pentax maker notes.
    var shutterCount: Int?
    var fNumber: Double?
    var focalLength: Double?
    var lens: String?

    /// The aperture as the camera shows it, like f/5.6.
    var apertureLabel: String? {
        guard let fNumber, fNumber > 0 else { return nil }
        return fNumber >= 10 ? String(format: "f/%.0f", fNumber) : String(format: "f/%g", (fNumber * 10).rounded() / 10)
    }
}

/// Turns a photo into pixels for measuring. RAW files are rendered with noise
/// reduction and sharpening turned off, so a single bright pixel isn't
/// smoothed away and sharpness isn't faked.
enum PhotoPixels {
    private static let context = CIContext(options: [.cacheIntermediates: false])
    private static let sRGB = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
    /// About 61 megapixels, a bit above the largest Pentax sensor.
    static let maximumPixels = 64_000_000

    static func image(_ url: URL) -> CIImage? {
        if ImageFormats.isRaw(url), let raw = CIRAWFilter(imageURL: url) {
            if raw.isLuminanceNoiseReductionSupported { raw.luminanceNoiseReductionAmount = 0 }
            if raw.isColorNoiseReductionSupported { raw.colorNoiseReductionAmount = 0 }
            if raw.isSharpnessSupported { raw.sharpnessAmount = 0 }
            if raw.isDetailSupported { raw.detailAmount = 0 }
            if raw.isMoireReductionSupported { raw.moireReductionAmount = 0 }
            if let output = raw.outputImage { return output }
        }
        return CIImage(contentsOf: url, options: [.applyOrientationProperty: true])
    }

    /// The pixels of `image`, or of the part `crop` covers. `crop` is in
    /// fractions of the picture, measured from the top left.
    static func render(_ image: CIImage, crop: CGRect? = nil) -> PhotoPixelData? {
        let extent = image.extent
        guard extent.width.isFinite, extent.height.isFinite, extent.width >= 3, extent.height >= 3 else { return nil }
        var area = extent
        if let crop {
            // Core Image measures from the bottom left.
            area = CGRect(x: extent.minX + crop.minX * extent.width,
                          y: extent.minY + (1 - crop.maxY) * extent.height,
                          width: crop.width * extent.width,
                          height: crop.height * extent.height).intersection(extent)
        }
        area = area.integral
        let width = Int(area.width), height = Int(area.height)
        guard width >= 3, height >= 3, width * height <= maximumPixels,
              let cg = context.createCGImage(image, from: area, format: .RGBA8, colorSpace: sRGB) else { return nil }
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        let drawn: Bool = bytes.withUnsafeMutableBytes { buffer -> Bool in
            guard let base = buffer.baseAddress,
                  let bitmap = CGContext(data: base, width: width, height: height, bitsPerComponent: 8,
                                         bytesPerRow: width * 4, space: sRGB,
                                         bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            bitmap.draw(cg, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        return drawn ? PhotoPixelData(width: width, height: height, rgba: bytes) : nil
    }

    /// A square patch around `point` (fractions from the top left), its side
    /// `fraction` of the photo's longer edge, as fractions of the photo.
    static func patch(around point: CGPoint, in extent: CGRect, fraction: CGFloat) -> CGRect {
        let w = max(1, extent.width), h = max(1, extent.height)
        let side = max(w, h) * fraction
        let fw = min(1, side / w), fh = min(1, side / h)
        let x = min(max(0, point.x - fw / 2), 1 - fw)
        let y = min(max(0, point.y - fh / 2), 1 - fh)
        return CGRect(x: x, y: y, width: fw, height: fh)
    }

    /// A smaller copy for showing on screen.
    static func preview(_ url: URL, maxPixelSize: Int = 1600) -> CGImage? {
        ImageDecoder.decode(url: url, maxPixelSize: maxPixelSize)?.image
    }

    static func facts(_ url: URL) -> PhotoFacts {
        var facts = PhotoFacts()
        if let source = CGImageSourceCreateWithURL(url as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary),
           let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] {
            let tiff = properties[kCGImagePropertyTIFFDictionary] as? [CFString: Any]
            let exif = properties[kCGImagePropertyExifDictionary] as? [CFString: Any]
            facts.model = (tiff?[kCGImagePropertyTIFFModel] as? String)?.trimmingCharacters(in: .whitespaces)
            if let seconds = (exif?[kCGImagePropertyExifExposureTime] as? NSNumber)?.doubleValue, seconds > 0 {
                facts.exposure = seconds >= 1 ? String(format: "%g s", seconds) : "1/\(Int((1 / seconds).rounded())) s"
            }
            if let list = exif?[kCGImagePropertyExifISOSpeedRatings] as? [NSNumber], let first = list.first {
                facts.iso = first.intValue
            }
            facts.fNumber = (exif?[kCGImagePropertyExifFNumber] as? NSNumber)?.doubleValue
            facts.focalLength = (exif?[kCGImagePropertyExifFocalLength] as? NSNumber)?.doubleValue
            facts.lens = (exif?[kCGImagePropertyExifLensModel] as? String)?.trimmingCharacters(in: .whitespaces)
        }
        if let data = try? Data(contentsOf: url, options: .alwaysMapped), data.count < 400 * 1024 * 1024 {
            let metadata = PentaxMetadataReader.read([UInt8](data))
            facts.temperature = metadata?.pentax?.cameraTemperature
            facts.shutterCount = metadata?.pentax?.shutterCount.map { Int($0) }
            if facts.model == nil { facts.model = metadata?.model }
        }
        return facts
    }
}
