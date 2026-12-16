import CoreGraphics

/// Finds the color an app icon "is": green for Spotify, blue for Safari. Used for the glow selection style.
public enum DominantColor {
    public struct RGB: Equatable {
        public var red, green, blue: CGFloat
    }

    private static let side = 32
    private static let bucketCount = 12

    /// `nil` when the image is mostly gray, white, black or transparent, so there's no color worth using.
    public static func of(_ image: CGImage) -> RGB? {
        var pixels = [UInt8](repeating: 0, count: side * side * 4)
        let drawn = pixels.withUnsafeMutableBytes { buffer -> Bool in
            guard let space = CGColorSpace(name: CGColorSpace.sRGB),
                  let context = CGContext(data: buffer.baseAddress, width: side, height: side, bitsPerComponent: 8,
                                          bytesPerRow: side * 4, space: space,
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: side, height: side))
            return true
        }
        return drawn ? of(premultipliedRGBA: pixels) : nil
    }

    static func of(premultipliedRGBA pixels: [UInt8]) -> RGB? {
        // Colors vote by hue, weighted by how vivid they are. The winning hue's average is the answer.
        var weights = [CGFloat](repeating: 0, count: bucketCount)
        var sums = [RGB](repeating: RGB(red: 0, green: 0, blue: 0), count: bucketCount)
        var opaque = 0
        var colorful = 0
        for i in stride(from: 0, to: pixels.count - 3, by: 4) {
            let alpha = CGFloat(pixels[i + 3]) / 255
            guard alpha > 0.5 else { continue }
            opaque += 1
            let r = min(1, CGFloat(pixels[i]) / 255 / alpha)
            let g = min(1, CGFloat(pixels[i + 1]) / 255 / alpha)
            let b = min(1, CGFloat(pixels[i + 2]) / 255 / alpha)
            let high = max(r, g, b), delta = high - min(r, g, b)
            guard high > 0.2, delta / high > 0.25 else { continue }
            colorful += 1

            var hue: CGFloat
            if high == r {
                hue = (g - b) / delta
            } else if high == g {
                hue = 2 + (b - r) / delta
            } else {
                hue = 4 + (r - g) / delta
            }
            if hue < 0 { hue += 6 }
            let bucket = Int(hue / 6 * CGFloat(bucketCount)) % bucketCount
            let weight = delta
            weights[bucket] += weight
            sums[bucket].red += r * weight
            sums[bucket].green += g * weight
            sums[bucket].blue += b * weight
        }
        guard opaque > 0, colorful * 20 >= opaque,
              let best = weights.indices.max(by: { weights[$0] < weights[$1] }), weights[best] > 0
        else { return nil }
        let total = weights[best]
        return RGB(red: sums[best].red / total, green: sums[best].green / total, blue: sums[best].blue / total)
    }
}
