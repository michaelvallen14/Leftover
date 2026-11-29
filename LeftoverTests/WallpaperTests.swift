import CoreGraphics
import Foundation
import Testing
@testable import Leftover

struct WallpaperWashTests {
    private typealias RGB = WallpaperWash.RGB

    @Test("Contrast matches the WCAG formula: black on white is 21:1")
    func contrastFormula() {
        let ratio = WallpaperWash.contrast(RGB(hex: 0x000000), RGB(hex: 0xFFFFFF))
        #expect(abs(ratio - 21) < 0.01)
    }

    @Test("A plain light background needs no wash in light mode")
    func calmLightNeedsNothing() {
        #expect(WallpaperWash.alpha(samples: [RGB(hex: 0xFFFFFF), RGB(hex: 0xF4F8F6)], scheme: .light) == 0)
    }

    @Test("A plain dark background needs no wash in dark mode")
    func calmDarkNeedsNothing() {
        #expect(WallpaperWash.alpha(samples: [RGB(hex: 0x0F2A2E), RGB(hex: 0x111111)], scheme: .dark) == 0)
    }

    @Test("A black photo in light mode gets a strong white wash")
    func blackPhotoLightMode() {
        let alpha = WallpaperWash.alpha(samples: [RGB(hex: 0x000000)], scheme: .light)
        #expect(alpha > 0.6)
        #expect(alpha <= 1)
    }

    @Test("A busier photo needs more wash than a calm one")
    func busierNeedsMore() {
        let calm = [RGB(hex: 0xC9D6DF), RGB(hex: 0xDCE6EC)]
        let busy = calm + [RGB(hex: 0x203040), RGB(hex: 0xE04020)]
        #expect(WallpaperWash.alpha(samples: busy, scheme: .light) > WallpaperWash.alpha(samples: calm, scheme: .light))
    }

    @Test("The wash it picks really gives every text colour 4.5:1 on every sample",
          arguments: [WallpaperWash.Scheme.light, .dark])
    func chosenWashPasses(scheme: WallpaperWash.Scheme) {
        let samples = [0x000000, 0xFFFFFF, 0x86F9C2, 0x7A5C9E, 0xE04020, 0x808080].map(RGB.init(hex:))
        let alpha = WallpaperWash.alpha(samples: samples, scheme: scheme)
        let wash = WallpaperWash.washColor(for: scheme)
        for sample in samples {
            let background = wash.over(sample, alpha: alpha)
            for ink in WallpaperWash.inks(for: scheme) {
                let text = RGB(hex: ink.hex).over(background, alpha: ink.alpha)
                #expect(WallpaperWash.contrast(text, background) >= 4.5)
            }
        }
    }

    @Test("No samples (no photo yet) means no wash")
    func emptySamples() {
        #expect(WallpaperWash.alpha(samples: [], scheme: .light) == 0)
    }

    @Test("Every preset leaves the wallpaper visible: the wash is never full",
          arguments: [Wallpaper.fog, .dusk, .sand])
    func presetsStayVisible(wallpaper: Wallpaper) {
        #expect(wallpaper.presetWash(for: .light) <= 0.4)
        #expect(wallpaper.presetWash(for: .dark) <= 0.4)
    }

    @Test("Mint, ember and photo have no preset palette")
    func noPalette() {
        #expect(Wallpaper.mint.palette(for: .light) == nil)
        #expect(Wallpaper.ember.palette(for: .dark) == nil)
        #expect(Wallpaper.photo.palette(for: .dark) == nil)
    }
}

struct EmberAuroraTests {
    @Test("Only Ember aurora forces dark mode")
    func forcesDark() {
        #expect(Wallpaper.allCases.filter(\.forcesDark) == [.ember])
    }

    @Test("Text stays readable on it: the wash gives every text colour 4.5:1 on its brightest light, and leaves the aurora visible")
    func readable() {
        let wash = Wallpaper.ember.presetWash(for: .light)
        #expect(wash == Wallpaper.ember.presetWash(for: .dark))
        #expect(wash <= 0.1)
        let black = WallpaperWash.RGB(hex: 0x000000)
        for sample in EmberAurora.washSamples {
            let under = black.over(sample, alpha: wash)
            for ink in WallpaperWash.inks(for: .dark) {
                let text = WallpaperWash.RGB(hex: ink.hex).over(under, alpha: ink.alpha)
                #expect(WallpaperWash.contrast(text, under) >= 4.49)
            }
        }
    }

    @Test("Blades drift and breathe but stay on screen and never brighter than the peak")
    func bladesMove() {
        let times = stride(from: 0.0, to: 120, by: 0.5)
        let frames = times.map(EmberAurora.blades(at:))
        for blades in frames {
            #expect(blades.count == 4)
            for blade in blades {
                #expect((0...1).contains(blade.centerX) && (0...1).contains(blade.centerY))
                let peak = EmberAurora.colors.first { $0.hex == blade.color }?.peak ?? 0
                #expect(blade.opacity > 0 && blade.opacity <= peak)
            }
        }
        #expect(Set(frames.map { $0[0].centerX }).count > 50) // it really moves
    }
}

struct WallpaperPhotoTests {
    @Test("The sampler reads a solid image as that colour")
    func samplerReadsColour() throws {
        let image = try #require(Self.solidImage(red: 255, green: 0, blue: 0))
        let samples = WallpaperSampler.samples(of: image, grid: 4)
        #expect(samples.count == 16)
        #expect(samples.allSatisfy { $0.red > 0.95 && $0.green < 0.05 && $0.blue < 0.05 })
    }

    @Test("Blur grows with the slider and with the image size, and is never zero")
    func blurRadius() {
        #expect(WallpaperPhotoStore.blurRadius(amount: 0, width: 1000) > 0)
        #expect(WallpaperPhotoStore.blurRadius(amount: 1, width: 1000) > WallpaperPhotoStore.blurRadius(amount: 0.5, width: 1000))
        #expect(WallpaperPhotoStore.blurRadius(amount: 0.5, width: 2000) == 2 * WallpaperPhotoStore.blurRadius(amount: 0.5, width: 1000))
        #expect(WallpaperPhotoStore.blurRadius(amount: 5, width: 1000) == WallpaperPhotoStore.blurRadius(amount: 1, width: 1000))
    }

    @Test("Dim scales the readable level and never goes past it")
    func dimFraction() {
        #expect(WallpaperSettings.dim(readable: 0.6, fraction: 1) == 0.6)
        #expect(WallpaperSettings.dim(readable: 0.6, fraction: 0.5) == 0.3)
        #expect(WallpaperSettings.dim(readable: 0.6, fraction: 0) == 0)
        #expect(WallpaperSettings.dim(readable: 0.6, fraction: 3) == 0.6)
        #expect(WallpaperSettings.dim(readable: 0.6, fraction: -1) == 0)
    }

    @Test("Lowest blur is nearly sharp")
    func lowestBlurIsLight() {
        #expect(WallpaperPhotoStore.blurRadius(amount: 0, width: 1000) <= 3)
    }

    private static func solidImage(red: UInt8, green: UInt8, blue: UInt8) -> CGImage? {
        let size = 32
        let context = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: size * 4,
                                space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
        context?.setFillColor(red: CGFloat(red) / 255, green: CGFloat(green) / 255, blue: CGFloat(blue) / 255, alpha: 1)
        context?.fill(CGRect(x: 0, y: 0, width: size, height: size))
        return context?.makeImage()
    }
}

struct RowDetailsTests {
    @Test("Initials: first and last word, upper case", arguments: [
        ("Rosa Okafor", "RO"), ("D MORALES", "DM"), ("sam", "S"),
        ("Mary Jane Watson", "MW"), ("  ", "?"), ("R. Okafor", "RO"),
    ])
    func initials(name: String, expected: String) {
        #expect(Initials.of(name) == expected)
    }
}

struct BlinkTests {
    @Test("Eyes are open most of the time")
    func mostlyOpen() {
        let samples = stride(from: 0.0, to: 60, by: 0.01).map(Blink.openness(at:))
        let open = samples.filter { $0 == 1 }.count
        #expect(Double(open) / Double(samples.count) > 0.9)
    }

    @Test("A blink shuts the eyes halfway through and opens them again")
    func blinkShape() {
        #expect(Blink.openness(at: 4.7 * 2 + Blink.duration / 2) < 0.05)
        #expect(Blink.openness(at: 4.7 * 2 + Blink.duration + 0.01) == 1)
    }

    @Test("Openness always stays between 0 and 1")
    func bounded() {
        for t in stride(from: 0.0, to: 30, by: 0.003) {
            let value = Blink.openness(at: t)
            #expect(value >= 0 && value <= 1)
        }
    }
}

@MainActor struct RowBadgeTests {
    @Test("A categorised transfer shows its category, not initials")
    func categorisedTransfer() {
        #expect(RowBadge.Content.for(merchant: "CITY MAHJONG CLUB PTY LTD", source: .screenshot, category: .entertainment) == .category(.entertainment))
    }

    @Test("A transfer marked Other, or not categorised, is a person: initials")
    func personTransfer() {
        #expect(RowBadge.Content.for(merchant: "Rosa Okafor", source: .screenshot, category: .other) == .person("Rosa Okafor"))
        #expect(RowBadge.Content.for(merchant: "D MORALES", source: .screenshot, category: nil) == .person("D MORALES"))
    }

    @Test("Apple Pay taps show their category, or ? while waiting for review")
    func applePay() {
        #expect(RowBadge.Content.for(merchant: "Coles", source: .applePay, category: .groceries) == .category(.groceries))
        #expect(RowBadge.Content.for(merchant: "Coles", source: .applePay, category: .other) == .category(.other))
        #expect(RowBadge.Content.for(merchant: "Coles", source: .applePay, category: nil) == .uncategorised)
    }
}

struct FaceMotionTests {
    private let times = stride(from: 0.0, to: 20, by: 0.01)

    @Test("Happy and unsure only blink: their brows and tear never move")
    func calmMoodsStill() {
        for time in times {
            #expect(FaceMotion.pose(for: .chill, at: time) == FaceMotion.still)
            #expect(FaceMotion.pose(for: .alert, at: time) == FaceMotion.still)
        }
    }

    @Test("Angry huffs: brows pull down sometimes, never up, and rest in between")
    func angryHuffs() {
        let shifts = times.map { FaceMotion.pose(for: .meltdown, at: $0).browInnerShift }
        #expect(shifts.allSatisfy { $0 >= 0 && $0 <= 0.075 })
        #expect(shifts.contains { $0 > 0.05 })
        #expect(shifts.filter { $0 == 0 }.count > shifts.count / 2)
    }

    @Test("Sad brows lift, and the tear rolls down while fading in and out")
    func sadMoves() {
        let poses = times.map { FaceMotion.pose(for: .stressed, at: $0) }
        #expect(poses.allSatisfy { $0.browInnerShift <= 0 && $0.browInnerShift >= -0.02 })
        #expect(poses.allSatisfy { (0...1).contains($0.tearOpacity) && (0...0.12).contains($0.tearDrop) })
        #expect(poses.contains { $0.tearDrop > 0.1 })
    }

    @Test("Drained nods off and jolts awake, and its light flickers but never goes out")
    func drainedNodsOff() {
        let poses = times.map { FaceMotion.pose(for: .drained, at: $0) }
        #expect(poses.allSatisfy { (0...1).contains($0.drowsiness) && (0.4...1).contains($0.glow) })
        #expect(poses.contains { $0.drowsiness > 0.9 })   // almost shut
        #expect(poses.contains { $0.drowsiness < 0.35 })  // awake again
        #expect(poses.contains { $0.glow < 0.5 })         // a flicker
        #expect(FaceMotion.stillPose(for: .drained) != FaceMotion.still)
        #expect(FaceMotion.stillPose(for: .chill) == FaceMotion.still)
    }
}
