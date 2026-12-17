import AppKit
import ImageIO

// Run by media.sh. Only the packaged artwork and synthetic poses are linked.
@main struct DemoMedia {
    static func main() throws {
        let args = CommandLine.arguments
        let art = URL(fileURLWithPath: args[1])
        let scratch = URL(fileURLWithPath: args[2])
        let output = URL(fileURLWithPath: args[3])
        let pet = try SisterRenderer(art: art)
        func frame(_ w: Int, _ h: Int, _ file: URL, _ draw: (CGContext) -> Void) throws {
            try autoreleasepool {
                let pixels = NSBitmapImageRep(
                    bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: h, bitsPerSample: 8, samplesPerPixel: 4,
                    hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: w * 4, bitsPerPixel: 32)!
                let c = NSGraphicsContext(bitmapImageRep: pixels)!.cgContext
                c.clear(CGRect(x: 0, y: 0, width: w, height: h))
                c.translateBy(x: 0, y: CGFloat(h))
                c.scaleBy(x: 1, y: -1)
                NSGraphicsContext.saveGraphicsState()
                NSGraphicsContext.current = NSGraphicsContext(cgContext: c, flipped: true)
                draw(c)
                NSGraphicsContext.restoreGraphicsState()
                guard let data = pixels.representation(using: .png, properties: [:]) else {
                    throw CocoaError(.fileWriteUnknown)
                }
                try data.write(to: file)
            }
        }
        func text(_ title: String, _ x: CGFloat, _ y: CGFloat, _ size: CGFloat, _ tint: Int, bold: Bool = false) {
            let line = NSAttributedString(
                string: title, attributes: [
                    .font: NSFont.systemFont(ofSize: size, weight: bold ? .bold : .medium),
                    .foregroundColor: color(tint)
                ])
            line.draw(at: CGPoint(x: round(x - line.size().width / 2), y: round(y - line.size().height / 2)))
        }
        func draw(_ c: CGContext, _ state: SisterState, _ t: Double, _ cx: CGFloat, _ y: CGFloat, _ w: CGFloat) {
            c.saveGState()
            c.translateBy(x: cx - w / 2, y: y)
            pet.drawCharacter(Pose(state, at: t), width: w)
            c.restoreGState()
        }
        // The cover is also the README demo. Its checkmark is explicitly marked as a fixture.
        for i in 0..<96 {
            let t = Double(i) / 12
            let middle: SisterState = i < 48 ? .input : .approval
            let right: SisterState = i < 20 ? .running : i < 69 ? .done : .idle
            let file = scratch.appendingPathComponent(String(format: "readme-%03d.png", i))
            try frame(1008, 358, file) { c in
                let tones = [0xfff3e1, 0xffe5d6, 0xfaf3de]
                for (k, tint) in tones.enumerated() {
                    let x = CGFloat(k * 336)
                    c.setFillColor(color(tint).cgColor)
                    c.fill(CGRect(x: x, y: 0, width: 336, height: 358))
                    for row in 0..<8 {
                        c.setFillColor(color(0x7e5342, 0.07).cgColor)
                        c.fill(CGRect(x: x, y: CGFloat(26 + row * 32), width: 336, height: 1))
                    }
                }
                draw(c, .running, t, 168, 10, 278)
                draw(c, middle, t.truncatingRemainder(dividingBy: 4), 504, 10, 278)
                draw(c, right, t - (i < 20 ? 0 : Double(i < 69 ? 20 : 69) / 12), 840, 10, 278)
                let captions = [
                    ("翻页", "WORKING"),
                    (i < 48 ? "等输入" : "待审批", i < 48 ? "INPUT" : "APPROVAL"),
                    ("模拟收工", "DEMO ONLY"),
                ]
                for (k, title) in captions.enumerated() {
                    let x = CGFloat(k * 336 + 168)
                    text(title.0, x, 296, 25, 0x372723, bold: true)
                    text(title.1, x, 328, 14, 0x80513a, bold: true)
                }
            }
        }
        try frame(1200, 630, output.appendingPathComponent("share.png")) { c in
            c.setFillColor(color(0xfff6e7).cgColor)
            c.fill(CGRect(x: 0, y: 0, width: 1200, height: 630))
            c.setFillColor(color(0xffe4c5).cgColor)
            c.fillEllipse(in: CGRect(x: 67, y: 58, width: 514, height: 514))
            draw(c, .running, 1.61, 324, 78, 480)
            text("小橘团", 872, 222, 114, 0x372623, bold: true)
            text("XiaoJuTuan", 872, 338, 66, 0xcb4e19, bold: true)
            text("Claude Chat + Code  ·  macOS", 872, 443, 31, 0x795545)
        }
        for look in SisterLook.allCases {
            let renderer = try SisterRenderer(art: art, look: look)
            try frame(380, 380, output.appendingPathComponent("look-\(look.rawValue).png")) { _ in
                renderer.drawCharacter(Pose(.idle, at: 1.7), width: 380)
            }
        }
        for lang in [PetLanguage.zh, .en] {
            PetLanguage.current = lang
            try frame(344, 492, output.appendingPathComponent("panel-\(lang.rawValue).png")) { c in
                c.scaleBy(x: 2, y: 2)
                pet.draw(Pose(.running, at: 1.5), size: CGSize(width: 172, height: 246),
                         load: MachineLoad(cpu: 24, ram: 61), application: .open, code: .lastIdle, chat: .replying)
            }
        }
        try frame(144, 144, output.appendingPathComponent("icon.png")) { _ in
            pet.drawCharacter(Pose(.idle, at: 1.1), width: 144)
        }
        for state in SisterState.allCases {
            let dir = scratch.appendingPathComponent(state.rawValue)
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            for i in 0..<60 {
                let t = Double(i) / 15
                try frame(640, 640, dir.appendingPathComponent(String(format: "%03d.png", i))) { _ in
                    pet.drawCharacter(Pose(state, at: t), width: 640)
                }
            }
            try frame(640, 640, dir.appendingPathComponent("poster.png")) { _ in
                pet.drawCharacter(Pose(state, at: 0, still: true), width: 640)
            }
        }
    }
}
