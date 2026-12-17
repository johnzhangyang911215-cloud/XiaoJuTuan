import AppKit

@main struct SisterIcon {
    static func main() throws {
        let art = URL(fileURLWithPath: CommandLine.arguments[1])
        let icon = URL(fileURLWithPath: CommandLine.arguments[2])
        let renderer = try SisterRenderer(art: art)
        // PNG-backed ICNS entries. Each length includes its four-byte tag and length.
        func chunk(_ tag: String, _ payload: Data) -> Data {
            let length = UInt32(payload.count + 8).bigEndian
            return Data(tag.utf8) + withUnsafeBytes(of: length) { Data($0) } + payload
        }
        var entries = Data()
        let sizes = [(16, "icp4", "ic11"), (32, "icp5", "ic12"), (128, "ic07", "ic13"),
                     (256, "ic08", "ic14"), (512, "ic09", "ic10")]
        for (width, standard, retina) in sizes {
            for (pixels, tag) in [(width, standard), (width * 2, retina)] {
                let image = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
                    bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                    colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 32)!
                let c = NSGraphicsContext(bitmapImageRep: image)!.cgContext
                c.translateBy(x: 0, y: CGFloat(pixels))
                c.scaleBy(x: 1, y: -1)
                NSGraphicsContext.saveGraphicsState()
                NSGraphicsContext.current = NSGraphicsContext(cgContext: c, flipped: true)
                renderer.drawCharacter(Pose(.idle, at: 1), width: CGFloat(pixels))
                NSGraphicsContext.restoreGraphicsState()
                entries.append(chunk(tag, image.representation(using: .png, properties: [:])!))
            }
        }
        try chunk("icns", entries).write(to: icon)
        guard let parsed = CGImageSourceCreateWithURL(icon as CFURL, nil),
              CGImageSourceGetCount(parsed) >= 5,
              (0..<CGImageSourceGetCount(parsed)).allSatisfy({ CGImageSourceCreateImageAtIndex(parsed, $0, nil) != nil })
        else { throw CocoaError(.fileReadCorruptFile) }
    }
}
