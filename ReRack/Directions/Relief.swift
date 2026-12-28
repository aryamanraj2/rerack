import Accelerate
import CoreText
import Metal
import UIKit

/// Words and numbers as soft edged masks that a shader can turn into cast or cut metal.
enum Relief {
    struct Line {
        var text: String
        var font: UIFont
        /// Middle of the line, as a share of the square's side.
        var y: Double
    }

    /// Up to two masks in the red and green channels. `soft` is the width of the slope in pixels.
    static func texture(side: Int, red: [Line], soft: Int, green: [Line] = []) -> MTLTexture? {
        let raised = blurred(mask(side: side, lines: red), side: side, by: soft), isPlain = green.isEmpty
        guard let texture = GPU.shared?.texture(isPlain ? .r8Unorm : .rg8Unorm, width: side, height: side, usage: .shaderRead) else { return nil }
        let pixels = isPlain ? raised : woven(raised, mask(side: side, lines: green), side: side)
        texture.replace(region: MTLRegionMake2D(0, 0, side, side), mipmapLevel: 0, withBytes: pixels, bytesPerRow: isPlain ? side : side * 2)
        return texture
    }

    static func mask(side: Int, lines: [Line]) -> [UInt8] {
        mask(width: side, height: side) { size in
            for line in lines {
                let text = NSAttributedString(string: line.text, attributes: [.font: line.font, .foregroundColor: UIColor.white])
                let box = text.boundingRect(with: size, options: [.usesLineFragmentOrigin], context: nil)
                text.draw(at: CGPoint(x: (size.width - box.width) / 2, y: size.height * line.y - box.height / 2))
            }
        }
    }

    /// Draws white on black, one byte a pixel, first row at the top.
    static func mask(width: Int, height: Int, draw: (CGSize) -> Void) -> [UInt8] {
        var pixels = [UInt8](repeating: 0, count: width * height)
        pixels.withUnsafeMutableBytes { bytes in
            guard let context = CGContext(data: bytes.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width,
                                          space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return }
            context.translateBy(x: 0, y: CGFloat(height))
            context.scaleBy(x: 1, y: -1)
            UIGraphicsPushContext(context)
            draw(CGSize(width: width, height: height))
            UIGraphicsPopContext()
        }
        return pixels
    }

    /// Two masks, byte by byte into one.
    private static func woven(_ red: [UInt8], _ green: [UInt8], side: Int) -> [UInt8] {
        var red = red, green = green, both = [UInt8](repeating: 0, count: side * side * 2)
        let count = vImagePixelCount(side)
        red.withUnsafeMutableBytes { red in
            green.withUnsafeMutableBytes { green in
                both.withUnsafeMutableBytes { both in
                    guard let start = both.baseAddress else { return }
                    let first = vImage_Buffer(data: red.baseAddress, height: count, width: count, rowBytes: side)
                    let second = vImage_Buffer(data: green.baseAddress, height: count, width: count, rowBytes: side)
                    withUnsafePointer(to: first) { first in
                        withUnsafePointer(to: second) { second in
                            var planes: [UnsafePointer<vImage_Buffer>?] = [first, second]
                            var channels: [UnsafeMutableRawPointer?] = [start, start + 1]
                            vImageConvert_PlanarToChunky8(&planes, &channels, 2, 2, count, count, side * 2, vImage_Flags(kvImageNoFlags))
                        }
                    }
                }
            }
        }
        return both
    }

    private static func blurred(_ pixels: [UInt8], side: Int, by amount: Int) -> [UInt8] {
        var input = pixels, output = pixels
        let kernel = UInt32(amount * 2 + 1)
        input.withUnsafeMutableBytes { source in
            output.withUnsafeMutableBytes { target in
                var from = vImage_Buffer(data: source.baseAddress, height: vImagePixelCount(side), width: vImagePixelCount(side), rowBytes: side)
                var to = vImage_Buffer(data: target.baseAddress, height: vImagePixelCount(side), width: vImagePixelCount(side), rowBytes: side)
                vImageTentConvolve_Planar8(&from, &to, nil, 0, 0, kernel, kernel, 0, vImage_Flags(kvImageEdgeExtend))
            }
        }
        return output
    }
}
