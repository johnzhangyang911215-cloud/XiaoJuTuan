import AppKit

// The same flipped AppKit drawing path as the floating panel, without screen capture.
@main struct RenderCheck {
    static func main() throws {
        let base = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
        let dest = URL(fileURLWithPath: CommandLine.arguments[2], isDirectory: true)
        var renderer = try SisterRenderer(art: base)
        var count = 0
        func expect(_ condition: Bool, _ name: String) {
            if !condition {
                fputs("FAIL  \(name)\n", stderr)
                exit(1)
            }
            count += 1
        }
        func snapshot(
            _ state: SisterState, _ t: Double, _ w: Int, _ scale: Int, _ name: String? = nil,
            load: MachineLoad? = nil, still: Bool = false, application: DesktopPresence? = nil,
            code: CodeSignal? = nil, tracking: Bool = true
        ) throws -> Data {
            let h =
                w
                + Int(SisterRenderer.captionHeight(width: CGFloat(w), meters: load != nil, local: application != nil))
            let size = CGSize(width: w, height: h)
            let pixels = NSBitmapImageRep(
                bitmapDataPlanes: nil, pixelsWide: w * scale, pixelsHigh: h * scale,
                bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 32)!
            let context = NSGraphicsContext(bitmapImageRep: pixels)!.cgContext
            context.translateBy(x: 0, y: CGFloat(h * scale))
            context.scaleBy(x: CGFloat(scale), y: -CGFloat(scale))
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: true)
            renderer.draw(
                Pose(state, at: t, still: still, review: code == .otherWait), size: size, load: load, application: application, code: code,
                trackCode: tracking)
            NSGraphicsContext.restoreGraphicsState()
            let data = pixels.representation(using: .png, properties: [:])!
            if let name { try data.write(to: dest.appendingPathComponent(name + ".png")) }
            let bytes = pixels.bitmapData!
            var edge = 0
            var solid = 0
            var green = 0
            for y in 0..<pixels.pixelsHigh {
                for x in 0..<pixels.pixelsWide {
                    let p = bytes + y * pixels.bytesPerRow + x * 4
                    if p[3] > 60 && (x == 0 || y == 0 || x == pixels.pixelsWide - 1 || y == pixels.pixelsHigh - 1) {
                        edge += 1
                    }
                    guard p[3] > 180, y < w * scale else { continue }
                    solid += 1
                    if Int(p[1]) > Int(p[0]) + 45 && Int(p[1]) > Int(p[2]) + 18 { green += 1 }
                }
            }
            expect(solid > w * w * scale * scale / 3, "missing body \(state) @\(w)x\(scale)")
            expect(edge == 0, "clipped visible artwork \(state) @\(w)x\(scale)")
            if state == .running {
                // The reader faces the pages. Between the two mittens, the
                // viewer should see the blue binding throughout a page turn.
                let side = w * scale
                for half in [34..<47, 53..<66] {
                    var blue = 0, area = 0
                    for y in side * 64 / 100..<side * 74 / 100 {
                        for x in side * half.lowerBound / 100..<side * half.upperBound / 100 {
                            let p = bytes + y * pixels.bytesPerRow + x * 4
                            if Int(p[2]) > Int(p[0]) + 22 && p[3] > 180 { blue += 1 }
                            area += 1
                        }
                    }
                    expect(blue * 2 > area, "outward-facing book cover \(renderer.look) @\(w)pt, t=\(t)")
                }
            }
            // Mochi uses 1.5× the original 23 by 30 eyes on a 420-point canvas.
            if renderer.look == .mochi && w == 420 && scale == 1 {
                for xc in [138, 270] {
                    var eyes: [CGPoint] = []
                    var bright = [CGPoint]()
                    for y in 130..<220 {
                        for x in (xc - 33)..<(xc + 33) {
                            let p = bytes + y * pixels.bytesPerRow + x * 4
                            if p[3] > 200 && p[0] < 115 && p[1] < 80 && p[2] < 90 {
                                eyes.append(CGPoint(x: x, y: y))
                            }
                            if p[3] > 200 && p[1] > 210 && p[2] > 200 { bright.append(CGPoint(x: x, y: y)) }
                        }
                    }
                    let xs = Set(eyes.map(\.x))
                    let ys = Set(eyes.map(\.y))
                    expect((33...37).contains(xs.count) && (43...48).contains(ys.count), "C eye size in \(state)")
                    let gleam = bright.filter { xs.contains($0.x) && ys.contains($0.y) }.count
                    expect((35...80).contains(gleam), "one small highlight in \(state)")
                    if state == .running {
                        expect(bright.allSatisfy { ys.contains($0.y) }, "paper must clear the eyes at full page lift")
                    }
                }
            }
            // Leave exposed casing between the clip and the lifted eyes.
            if (state == .input || state == .approval) && t > 0.6 && scale == 2 {
                let side = w * scale
                let clear = (side * 18 / 100..<side * 25 / 100).filter { y in
                    (side * 33 / 100..<side * 39 / 100).allSatisfy { x in
                        let p = bytes + y * pixels.bytesPerRow + x * 4
                        return p[3] > 200 && p[0] > 165 && p[1] > 75 && p[1] > p[2]
                    }
                }
                expect(clear.count >= scale, "clip touches the face at \(w)pt")
            }
            if state != .done || (t == 0 && !still) {
                expect(green == 0, "a green mark must never precede success")
            } else if t >= 1.1 {
                expect(green > 15 * scale * scale, "check must be visible at \(w)pt")
            }
            return data
        }
        let missing = MachineLoad(cpu: nil, ram: nil)
        let zero = MachineLoad(cpu: 0, ram: 0)
        let full = MachineLoad(cpu: 100, ram: 100)
        expect(MachineLoad(cpu: -1, ram: 101) == missing, "reject out-of-range counters")
        expect(missing != zero && full != zero, "zero, hundred and missing differ")
        expect(renderer.look == .mochi, "launch with the default Mochi look")
        for language in [PetLanguage.en, .zh] {
            PetLanguage.current = language
            for width in [124, 172, 228, 282] {
                for scale in 1...2 {
                    for reading: MachineLoad? in [nil, missing, full] {
                        var variants = Set<Data>()
                        for app in DesktopPresence.allCases {
                            let frame = try snapshot(.idle, 1.4, width, scale, load: reading, application: app)
                            variants.insert(frame)
                        }
                        expect(variants.count == 3, "the three app states are distinct even with missing meters")
                        var codeFrames = Set<Data>()
                        for signal in CodeSignal.allCases {
                            let name = width == 124 && scale == 2 && reading == nil ? "sample-\(language.rawValue)-\(signal)" : nil
                            let state: SisterState = signal == .noSession || signal == .lastIdle ? .idle : signal.task
                            let frame = try snapshot(
                                state, 1.45, width, scale, name, load: reading, application: .open, code: signal)
                            codeFrames.insert(frame)
                        }
                        codeFrames.insert(try snapshot(.idle, 1.45, width, scale, load: reading, application: .open, tracking: false))
                        expect(codeFrames.count == CodeSignal.allCases.count + 1, "Code labels, without or with load")
                    }
                }
            }
            for state in SisterState.allCases {
                _ = try snapshot(state, 1.65, 124, 2, "caption-\(language.rawValue)-\(state.rawValue)")
            }
        }
        for state in [SisterState.idle, .running, .approval, .input] {
            _ = try snapshot(state, 1.4, 420, 1, "eyes-\(state.rawValue)")
        }
        for look in SisterLook.allCases {
            renderer = try SisterRenderer(art: base, look: look)
            let review = try snapshot(.unknown, 1.45, 124, 2, application: .open, code: .otherWait)
            let unknown = try snapshot(.unknown, 1.45, 124, 2, application: .open, code: .invalid)
            let question = try snapshot(.input, 1.45, 124, 2, application: .open, code: .input)
            let character = { (data: Data) -> Data in
                let image = NSBitmapImageRep(data: data)!
                return Data(bytes: image.bitmapData!, count: image.bytesPerRow * 248)
            }
            expect(character(review) != character(unknown), "waiting looks awake even when its kind is unknown")
            expect(character(review) != character(question), "only an explicit input request uses a question mark")
            for state in SisterState.allCases {
                for width in [124, 172, 228, 282] {
                    for scale in 1...2 {
                        let name =
                            scale == 2 && [124, 282].contains(width)
                            ? "\(look.rawValue)-\(state.rawValue)-\(width)" : nil
                        _ = try snapshot(state, 1.54, width, scale, name)
                        _ = try snapshot(state, 1.54, width, scale, load: full)
                    }
                }
                let stillA = try snapshot(state, 0, 124, 1, load: full, still: true)
                let stillB = try snapshot(state, 6, 124, 1, load: full, still: true)
                expect(stillA == stillB, "reduced motion holds the key pose for \(state)")
            }
            let levels = try [missing, zero, full, MachineLoad(cpu: 0, ram: 100), MachineLoad(cpu: 100, ram: 0)].map {
                try snapshot(.idle, 0.5, 124, 1, load: $0)
            }
            expect(Set(levels).count == 5, "meter values do not disappear at the smallest size")
            for state in [SisterState.running, .input, .approval, .done] {
                var frames = Set<Data>()
                for i in 0...24 {
                    let label = i % 4 == 0 ? "\(look.rawValue)-\(state.rawValue)-t\(i)" : nil
                    frames.insert(try snapshot(state, Double(i) / 10, 124, 2, label))
                }
                expect(frames.count > 14, "\(state) is frozen")
            }
        }
        print("\(count) rendering checks passed at 124/172/228/282 pt, 1x and 2x")
    }
}
