import UIKit
import XCTest

struct SnapshotComparer {
    struct Bitmap {
        let width: Int
        let height: Int
        var pixels: [UInt8]

        init?(_ image: UIImage) {
            guard let cg = image.cgImage else { return nil }
            width = cg.width
            height = cg.height
            pixels = [UInt8](repeating: 0, count: width * height * 4)
            let drawn = pixels.withUnsafeMutableBytes { buffer -> Bool in
                guard let context = CGContext(
                    data: buffer.baseAddress,
                    width: width,
                    height: height,
                    bitsPerComponent: 8,
                    bytesPerRow: width * 4,
                    space: CGColorSpaceCreateDeviceRGB(),
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                ) else { return false }
                context.draw(cg, in: CGRect(x: 0, y: 0, width: width, height: height))
                return true
            }
            if !drawn { return nil }
        }

        func image() -> UIImage? {
            var copy = pixels
            return copy.withUnsafeMutableBytes { buffer -> UIImage? in
                guard let context = CGContext(
                    data: buffer.baseAddress,
                    width: width,
                    height: height,
                    bitsPerComponent: 8,
                    bytesPerRow: width * 4,
                    space: CGColorSpaceCreateDeviceRGB(),
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                ), let cg = context.makeImage() else { return nil }
                return UIImage(cgImage: cg)
            }
        }
    }

    struct Result {
        let changedFraction: Double
        let diff: UIImage?
        let sizeMismatch: Bool
    }

    static let channelThreshold = 24

    static func compare(reference: UIImage, actual: UIImage, ignoring masks: [CGRect]) -> Result {
        guard let ref = Bitmap(reference), let cur = Bitmap(actual) else {
            return Result(changedFraction: 1, diff: nil, sizeMismatch: true)
        }
        guard ref.width == cur.width, ref.height == cur.height else {
            return Result(changedFraction: 1, diff: nil, sizeMismatch: true)
        }

        var diff = ref
        var changed = 0
        var counted = 0
        for y in 0..<ref.height {
            for x in 0..<ref.width {
                let i = (y * ref.width + x) * 4
                let masked = masks.contains { $0.contains(CGPoint(x: x, y: y)) }
                let gray = UInt8((Int(ref.pixels[i]) + Int(ref.pixels[i + 1]) + Int(ref.pixels[i + 2])) / 3)
                let faded = UInt8(255 - (255 - Int(gray)) / 4)
                if masked {
                    diff.pixels[i] = faded / 2 + 64
                    diff.pixels[i + 1] = faded / 2 + 64
                    diff.pixels[i + 2] = faded / 2 + 127
                    diff.pixels[i + 3] = 255
                    continue
                }
                counted += 1
                let delta = max(
                    abs(Int(ref.pixels[i]) - Int(cur.pixels[i])),
                    abs(Int(ref.pixels[i + 1]) - Int(cur.pixels[i + 1])),
                    abs(Int(ref.pixels[i + 2]) - Int(cur.pixels[i + 2]))
                )
                if delta > channelThreshold {
                    changed += 1
                    diff.pixels[i] = 255
                    diff.pixels[i + 1] = 0
                    diff.pixels[i + 2] = 60
                } else {
                    diff.pixels[i] = faded
                    diff.pixels[i + 1] = faded
                    diff.pixels[i + 2] = faded
                }
                diff.pixels[i + 3] = 255
            }
        }
        let fraction = counted == 0 ? 0 : Double(changed) / Double(counted)
        return Result(changedFraction: fraction, diff: diff.image(), sizeMismatch: false)
    }
}
