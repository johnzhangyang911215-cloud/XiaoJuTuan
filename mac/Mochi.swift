import AppKit

// The C look is a single inflated block. The shoulder tabs and the four toes stay
// visible even while the little notebook is open.
extension SisterRenderer {
    func drawMochi(_ p: Pose, sleeve: CGImage) {
        let cuddle = p.state == .idle ? p.hug : 0.0
        let settle = p.quiet ? 3.0 : 0.0
        let y = 202 + p.breathe * 3 - p.lift * 4 + cuddle * 5 + 5 * p.nod + settle
        let tilt =
            -0.035 + 0.105 * p.lift - 0.048 * cuddle
            + (p.quiet ? 0.065 : 0) + (p.openBook ? 0.025 * sin(.pi * p.page) : 0)

        soften(150, 13, 0x653420, 0.26, x: 210, y: 379)
        for s in [-1.0, 1.0] {
            soften(64, 7, 0x442224, 0.25, x: 210 + s * 80, y: 377)
        }
        sprite(feet, 210, 330, 420, 420)
        at(210, y, tilt) {
            let pressure = 0.023 * cuddle + 0.035 * p.nod
            c.scaleBy(x: 1 + 0.50 * pressure, y: 1 - pressure)
            shadow(8, 0.31) { sprite(shell, 0, 0, 420, 420) }
            mochiFace(p)
        }

        // The broad end of each curved mitten points inwards. The shoulder
        // stays planted while the wrists turn towards the next sheet.
        let b = p.breathe * 1.65
        let turn = sin(.pi * p.page)
        for s in [-1.0, 1.0] {
            let reach = s < 0 ? turn * (1 - ease(p.page, 0.42, 0.86))
                : 0.52 * turn * ease(p.page, 0.25, 0.73)
            let pen = p.state == .done && s > 0
            let x: Double
            let handY: Double
            let angle: Double
            let width: Double
            if pen {
                // Retract the forearm under the palm once the pen lifts.
                x = 121 + 12 * p.check + 2 * p.penLift
                handY = 263 + b - 20 * p.check - 7 * p.penLift
                angle = 0.64 - 0.36 * p.check
                width = 116 - 42 * p.check
            } else if p.openBook {
                x = 121 - 12 * reach
                handY = 257 + b - 22 * reach
                angle = 0.44 - 0.45 * reach
                width = 116
            } else if p.waiting {
                x = 100 - 7 * p.hug
                handY = 264 + b - 5 * p.hug
                angle = 0.47 - 0.05 * p.hug
                width = 151
            } else {
                x = 109 - 24 * cuddle
                handY = y + 60 + s * 3 - cuddle * 7 + settle
                angle = 0.62 - 0.30 * cuddle + (p.quiet ? 0.14 : 0)
                width = 123 + 39 * cuddle
            }
            at(206 + s * x, handY, -s * angle) {
                if s > 0 { c.scaleBy(x: -1, y: 1) }
                shadow(10, 0.38) {
                    let height = p.waiting || p.openBook ? 138.0 : 123 * 1.17 + 9 * cuddle
                    sprite(sleeve, 0, 0, width, height - (pen ? 26 * p.check : 0))
                }
            }
        }
        if p.openBook {
            at(206, 294 + b, -0.02, scale: 0.825) { openJournal(p) }
        } else if p.waiting {
            at(205 + p.lookX * 0.3, 281 + b - p.hug * 11, -0.12 + p.hug * 0.088) {
                shadow(10, 0.32) { sprite(journal, 0, 0, 141, 131) }
                let d = 62.0 - 8.0 * p.hug
                hand(-d, 5, 74, 78, 0.46)
                hand(d, 7, 74, 78, -0.43)
            }
        }
        if p.waiting || p.quiet { prompt(p) }
    }

    private func mochiFace(_ p: Pose) {
        let ink = color(0x32202a)
        let gazeX = p.state == .idle ? 0 : p.lookX
        let gazeY = p.state == .idle ? 0 : p.lookY - (p.state == .done ? 4.0 : 0.0)
        at(-6 + gazeX, -20 + gazeY) {
            for side in [-1.0, 1.0] {
                soften(34, 16, 0xfe4657, p.quiet ? 0.28 : 0.66, x: 86 * side, y: 24)
                at(66 * side, 0) { mochiEye(p, ink: ink) }
            }
            if p.quiet {
                curve(ink, 5.3, (-9.5, 20), (0, 11), (9.5, 20))
            } else if p.state == .input {
                ellipse(0, 17, 5.4, 6.3, ink)
            } else {
                let corner = p.state == .running || p.state == .approval ? 20.5 : 26.5 + 5 * p.check
                curve(ink, 5.3, (-9.5, 15), (0, corner), (9.5, 15))
            }
        }
    }

    private func mochiEye(_ p: Pose, ink: NSColor) {
        // C keeps both source dimensions at 150%, including reading and prompts.
        let w = 23.0 * 1.5
        let blink = p.closedEyes ? 1 : max(p.blink, ease(p.nod, 0.46, 0.48))
        let h = 30.0 * 1.5 * (1 - blink)
        if h < 5 {
            if p.nod > 0.8 {
                curve(ink, 6.5, (-13, 3), (0, -13), (13, 3))
            } else {
                curve(ink, 5.9, (-13, -1), (0, 9), (13, -1))
            }
            return
        }
        let rim = NSBezierPath(
            roundedRect: CGRect(x: -w / 2, y: -h / 2, width: w, height: h),
            xRadius: w * 0.41, yRadius: min(h / 2, w * 0.41))
        shadow(2.5, 0.18) {
            ink.setFill()
            rim.fill()
        }
        at(0, 0) {
            rim.addClip()
            gradient(-h / 2, h / 2, [0x493239, 0x281b24, 0x2e1c24, 0x674038])
            if h > 14 {
                ellipse(-w * 0.151, -h * 0.22, w * 0.128, w * 0.131, color(0xfff9ea, 0.98))
            }
        }
    }
}
