import CoreImage
import Foundation
import ImageIO
import UniformTypeIdentifiers
import WidgetKit

/// Turns a picked photo into a wallpaper: shrinks it, blurs it once (so no
/// screen has to blur it live), works out the readability wash, and saves it
/// to the App Group for the app and the widget. The photo never leaves the
/// phone.
nonisolated enum WallpaperPhotoStore {
    enum Failure: Error { case unreadable, noFolder }

    /// Longest side kept for the app, and for the widget.
    static let appMaxPixels = 1600
    static let widgetMaxPixels = 600

    /// Saves a newly picked photo and renders it with the current blur.
    static func save(photoData: Data) throws {
        guard let source = CGImageSourceCreateWithData(photoData as CFData, nil),
              let image = thumbnail(of: source, maxPixels: appMaxPixels)
        else { throw Failure.unreadable }
        guard let url = WallpaperSettings.originalPhotoURL else { throw Failure.noFolder }
        try prepareFolder()
        try writeJPEG(image, to: url)
        try render(blur: WallpaperSettings.photoBlur)
    }

    /// Blurs the saved original by `blur` (0 to 1) and stores the results.
    static func render(blur: Double) throws {
        guard let originalURL = WallpaperSettings.originalPhotoURL,
              let photoURL = WallpaperSettings.photoURL,
              let widgetURL = WallpaperSettings.widgetPhotoURL
        else { throw Failure.noFolder }
        guard let source = CGImageSourceCreateWithURL(originalURL as CFURL, nil),
              let original = CGImageSourceCreateImageAtIndex(source, 0, nil),
              let blurred = blurred(original, amount: blur)
        else { throw Failure.unreadable }

        try writeJPEG(blurred, to: photoURL)
        if let small = resized(blurred, maxPixels: widgetMaxPixels) {
            try writeJPEG(small, to: widgetURL)
        }

        let samples = WallpaperSampler.samples(of: blurred)
        let defaults = AppGroup.defaults
        defaults.set(blur, forKey: WallpaperSettings.Key.photoBlur)
        defaults.set(WallpaperWash.alpha(samples: samples, scheme: .light), forKey: WallpaperSettings.Key.photoWashLight)
        defaults.set(WallpaperWash.alpha(samples: samples, scheme: .dark), forKey: WallpaperSettings.Key.photoWashDark)
        defaults.set(defaults.integer(forKey: WallpaperSettings.Key.photoVersion) + 1, forKey: WallpaperSettings.Key.photoVersion)
        WidgetCenter.shared.reloadAllTimelines()
    }

    static var hasPhoto: Bool {
        guard let url = WallpaperSettings.photoURL else { return false }
        return FileManager.default.fileExists(atPath: url.path(percentEncoded: false))
    }

    // MARK: - Image work

    private static let context = CIContext()

    /// Blur radius scales with the image, so it looks the same at any size.
    /// 0 is nearly sharp (a hint of softness keeps edges from shimmering
    /// behind glass); 1 is a soft colour wash.
    static func blurRadius(amount: Double, width: Int) -> Double {
        let clamped = min(max(amount, 0), 1)
        return Double(width) * (0.002 + 0.033 * clamped)
    }

    private static func blurred(_ image: CGImage, amount: Double) -> CGImage? {
        let input = CIImage(cgImage: image)
        let output = input
            .clampedToExtent()
            .applyingGaussianBlur(sigma: blurRadius(amount: amount, width: image.width))
            .cropped(to: input.extent)
        return context.createCGImage(output, from: input.extent)
    }

    private static func resized(_ image: CGImage, maxPixels: Int) -> CGImage? {
        let scale = Double(maxPixels) / Double(max(image.width, image.height))
        guard scale < 1 else { return image }
        let output = CIImage(cgImage: image).transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        return context.createCGImage(output, from: output.extent)
    }

    /// Reads the photo already shrunk and turned the right way up.
    private static func thumbnail(of source: CGImageSource, maxPixels: Int) -> CGImage? {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixels,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }

    private static func prepareFolder() throws {
        guard let folder = WallpaperSettings.folder else { throw Failure.noFolder }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    private static func writeJPEG(_ image: CGImage, to url: URL) throws {
        try prepareFolder()
        guard let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.jpeg.identifier as CFString, 1, nil)
        else { throw Failure.unreadable }
        CGImageDestinationAddImage(destination, image, [kCGImageDestinationLossyCompressionQuality: 0.85] as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { throw Failure.unreadable }
    }
}

/// Reads a grid of colours from an image, for the readability check.
nonisolated enum WallpaperSampler {
    /// The image shrunk to `grid` x `grid` pixels; each pixel is one sample.
    static func samples(of image: CGImage, grid: Int = 24) -> [WallpaperWash.RGB] {
        var pixels = [UInt8](repeating: 0, count: grid * grid * 4)
        let drawn: Bool = pixels.withUnsafeMutableBytes { buffer in
            guard let context = CGContext(
                data: buffer.baseAddress, width: grid, height: grid,
                bitsPerComponent: 8, bytesPerRow: grid * 4,
                space: CGColorSpace(name: CGColorSpace.sRGB)!,
                bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
            ) else { return false }
            context.interpolationQuality = .medium
            context.draw(image, in: CGRect(x: 0, y: 0, width: grid, height: grid))
            return true
        }
        guard drawn else { return [] }
        return stride(from: 0, to: pixels.count, by: 4).map { i in
            WallpaperWash.RGB(red: Double(pixels[i]) / 255, green: Double(pixels[i + 1]) / 255, blue: Double(pixels[i + 2]) / 255)
        }
    }
}
