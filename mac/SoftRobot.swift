import AppKit

extension SisterRenderer {
    func drawSoftRobot(_ p: Pose) {
        let plush = look == .plush
        let settle = p.quiet ? 3.0 : 0.0
        let lift = p.lift
        let cuddle = p.state == .idle ? p.hug : 0
        let y = 211.0 + p.breathe * 2.9 - lift * 4 + settle + 4 * cuddle + 5 * p.nod
        let tilt = (p.quiet ? 0.04 : p.tilt) + 0.022 * lift - 0.070 * cuddle
        at(210, 368) {
            soften(140, 12, 0x591f24, 0.25)
            for s in [-1.0, 1.0] {
                soften(61, 8, 0x3e1e23, 0.35, x: 84 * s)
            }
        }
        sprite(feet, 210, 330, 420, 401)
        at(210, y, tilt) {
            c.scaleBy(x: 1 + p.nod * 0.012, y: 1 - p.nod * 0.041)
            shadow(7, 0.30) { sprite(shell, 0, 0, 420, 420) }
            softFace(p)
        }
        let b = p.breathe * 1.7
        let rise = sin(.pi * p.page)
        for s in [-1.0, 1.0] {
            let raised = p.state == .done ? (s > 0 ? 0.9 + 0.4 * p.check : 0)
                : s < 0 ? rise * (1 - ease(p.page, 0.42, 0.86)) : 0.52 * rise * ease(p.page, 0.25, 0.73)
            let opening = p.openBook ? 1.0 : 0.0
            at(207 + 115 * s, 272 + b - 5 * p.hug - 26 * raised, -s * (0.45 - 0.23 * opening - 0.63 * raised)) {
                shadow(8, 0.29) {
                    sprite(palm, 0, 0, 132 - opening * 19, 73)
                }
            }
        }
        if p.openBook {
            at(206, 291 + b, -0.016, scale: 0.885) { openJournal(p) }
        } else {
            let angle = p.quiet ? 0.048 : -0.13 + p.hug * 0.094
            at(205 + p.lookX * 0.36, 281 + b - p.hug * 12 - settle, angle, scale: plush ? 0.94 : 0.96) {
                shadow(12, 0.42) { sprite(journal, 0, 0, 172, 152) }
                let curl = 8.0 * p.hug + 1.6 * p.breathe
                hand(-69 + curl, 3 + 3 * p.hug, 95, 92, 0.46)
                hand(69 - curl, 8 - 5 * p.hug, 95, 92, -0.43)
            }
        }
        if p.waiting || p.quiet { prompt(p) }
    }

    func soften(
        _ width: Double, _ height: Double, _ hex: Int, _ alpha: Double,
        x: Double = 0, y: Double = 0
    ) {
        at(x, y) {
            c.scaleBy(x: width, y: height)
            let stops = [1.0, 0.54, 0].map { color(hex, $0 * alpha).cgColor } as CFArray
            let fill = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: stops, locations: nil)!
            c.drawRadialGradient(
                fill, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: 1, options: [])
        }
    }

    func softFace(_ p: Pose) {
        let eyeX = look == .plush ? 59.0 : 62.0
        let y = look == .gentle ? -38.0 : -33.0
        at(-6 + p.lookX, y + p.lookY) {
            for side in [-1.0, 1.0] {
                let cheek = p.quiet ? 0.27 : (0.67 + 0.11 * p.check)
                at(side * (eyeX + 27), 23, -0.085 * side) {
                    soften(33, 16.5, 0xff4257, cheek)
                    ellipse(0, 0, 15, 6, color(0xff6372, cheek * 0.55))
                    ellipse(-6, -2, 3.8, 1.8, color(0xffefe3, 0.76))
                }
                at(side * eyeX, 0) {
                    softEye(p)
                    if p.quiet || p.waiting {
                        let amount = p.quiet ? 5.0 : 1.5
                        curve(
                            color(0x723023, 0.87), 4.7, (-side * 10, -33 - amount),
                            (0, -34), (side * 9, -33 + amount * 0.55))
                    }
                }
            }
            let lip = color(0x4c201f)
            if p.waiting {
                if p.state == .input {
                    ellipse(0, 23, 6.6, 6 + 2 * p.lift, lip)
                } else {
                    curve(lip, 5.4, (-9, 21), (0, 26), (9, 21))
                }
            } else if p.quiet {
                curve(lip, 5.4, (-10, 26), (0, 20), (10, 26))
            } else {
                let smile = p.state == .done ? 17 * p.check + 3 : p.state == .idle ? 14.0 : 6.0
                curve(lip, 5.9, (-12, 20), (0, 20 + smile), (12, 20))
            }
        }
    }

    private func softEye(_ p: Pose) {
        let blink = p.closedEyes ? 1 : max(p.blink, ease(p.nod, 0.46, 0.48))
        let plush = look == .plush
        let w = plush ? 47.0 : 42.0
        let h = (p.waiting ? 47.0 + p.lift * 6 : p.state == .running ? 40.0 : 47.0) * (1 - blink)
        let k = plush ? 0.5 : 0.407
        if h < 5 {
            if p.nod > 0.8 {
                curve(ink, 6.8, (-14, 3), (0, -14), (14, 3))
            } else {
                curve(ink, 6, (-15, -1), (0, 10), (15, -1))
            }
            return
        }
        let rim = CGPath(
            roundedRect: CGRect(x: -w / 2, y: -h / 2, width: w, height: h),
            cornerWidth: w * k, cornerHeight: min(h / 2, w * k), transform: nil)
        shadow(2.8, 0.22) {
            c.addPath(rim)
            c.setFillColor(ink.cgColor)
            c.fillPath()
        }
        at(0, 0) {
            c.addPath(rim)
            c.clip()
            gradient(-h / 2, h / 2, [0x502f30, 0x201420, 0x412325, 0x914738])
            let dx = p.lookX * 0.56
            let dy = p.lookY * 0.39
            ellipse(dx, dy - 2, w * 0.455, h * 0.428, color(0x21141e))
            if h > 15 {
                ellipse(dx - 6.5, dy - 8, 6.15, 6.5, color(0xfffbee))
                ellipse(dx + 6.8, dy + 4, 2.8, 2.8, color(0xffeddb, 0.93))
                curve(color(0xffb081, 0.59), 1.8, (-7, h / 2 - 5), (0, h / 2 - 1.3), (7, h / 2 - 5))
            }
        }
    }
}
