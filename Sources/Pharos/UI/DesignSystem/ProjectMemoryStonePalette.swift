import SwiftUI

enum ProjectMemoryStonePalette {
    struct Stone {
        let fill: Color
        let ink: Color
    }

    private static let linear = (0...255).map { value in
        let channel = Double(value) / 255
        return channel <= 0.04045 ? channel / 12.92 : pow((channel + 0.055) / 1.055, 2.4)
    }

    static func stones(count: Int, scheme: ColorScheme) -> [Stone] {
        guard count > 0 else { return [] }
        let levels = scheme == .dark ? 30...239 : 163...241
        let variants = (count - 1) / levels.count + 1
        let tintWidth = Int(Double(variants).squareRoot().rounded(.up))
        let lastSample = levels.count * variants - 1
        var shades = (0..<count).map { index in
            let sample = index * lastSample / max(1, count - 1)
            let gray = levels.lowerBound + sample / variants
            let offset = sample % variants
            let start = min(max(gray - tintWidth / 2, 0), 256 - tintWidth)
            return SIMD3(start + offset % tintWidth, gray, start + offset / tintWidth)
        }

        if variants > 1 {
            // Near-neutral variants preserve unique fills when the pure gray ramp runs out.
            shades.sort { luminance($0) < luminance($1) }
        }
        if scheme == .dark {
            shades.reverse()
        }

        return shades.map { shade in
            let fill = Color(.sRGB, red: Double(shade.x) / 255, green: Double(shade.y) / 255,
                             blue: Double(shade.z) / 255)
            // Black has greater contrast than white above this luminance.
            return Stone(fill: fill, ink: luminance(shade) >= 0.179 ? .black : .white)
        }
    }

    private static func luminance(_ shade: SIMD3<Int>) -> Double {
        0.2126 * linear[shade.x] + 0.7152 * linear[shade.y] + 0.0722 * linear[shade.z]
    }
}
