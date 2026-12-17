import AppKit

extension SisterRenderer {
    // Open spread, viewed from slightly above. Page coordinates pivot around the gutter.
    func openJournal(_ p: Pose) {
        let rise = sin(.pi * p.page)
        let done = p.state == .done
        let right = (114 - (look.soft ? 44 : 23) * rise, 8 - 37 * rise)
        if !look.soft {
            forearm((-158, -40), (-114, 8))
            forearm((168, -40), done ? (129, -28 - 39 * p.check) : right)
        }
        shadow(8, 0.43) {
            for side in [-1.0, 1.0] {
                let cover = leaf(side, width: 119, halfHeight: 53, arc: 25)
                stroke(cover, color(0x212846), 16)
                stroke(cover, color(0x495581), 9)
            }
        }
        for side in [-1.0, 1.0] {
            let sheet = leaf(side, width: 116, halfHeight: 47, arc: 23)
            at(0, 4) { paint(sheet, [0xe0a468, 0xffdeb1, 0xc98b59]) }
            at(0, -3) {
                paint(sheet, [0xfffdf1, 0xfff4d8, 0xffdfb5])
                if side < 0 || !done { ruling(side, width: 116, arc: 23) }
            }
        }
        line(color(0x9d5933, 0.19), 9, (0, -49), (0, 43))
        line(color(0xb56b47, 0.43), 3, (0, -49), (0, 43))
        // Woven bookmark, tucked below the endpapers.
        line(color(0x922b2c), 14, (-68, 36), (-70, 60))
        line(color(0xf85936), 10, (-69, 36), (-71, 60))
        if rise > 0.001 {
            let cosA = cos(.pi * p.page)
            let side = cosA < 0 ? -1.0 : 1.0
            let width = abs(cosA) * 114
            // Project the lifted edge upward as the sheet rotates. The curl follows
            // the corner, with a separate shadow sliding across the facing page.
            let curl = 31 * rise
            let paper = leaf(side, width: width, halfHeight: 47, arc: 23 + curl, lift: curl)
            at(0, -3) {
                let shade = leaf(side, width: width + 8, halfHeight: 46, arc: 22)
                c.setFillColor(color(0x85502e, 0.23 * rise).cgColor)
                c.addPath(shade)
                c.fillPath()
                shadow(3, 0.24) {
                    paint(paper, side > 0 ? [0xfffefa, 0xfff6dc, 0xe6b283] : [0xfff2d2, 0xffebc6, 0xebb27c])
                }
                stroke(paper, color(0xbc824f, 0.8), 2.8)
                if width > 22 { ruling(side, width: width, arc: 23 + curl, lift: curl) }
            }
        }
        hand(-114, 8, 82, 85, 0.19)
        if done {
            writeCheck(p)
        } else {
            hand(right.0, right.1, 82, 85, -0.19 - 0.41 * rise)
        }
    }

    private func leaf(
        _ side: Double, width: Double, halfHeight h: Double, arc: Double,
        lift: Double = 0
    ) -> CGPath {
        let x = side * width
        let page = CGMutablePath()
        page.move(to: CGPoint(x: 0, y: -h))
        page.addQuadCurve(to: CGPoint(x: x, y: -h - 8 - lift), control: CGPoint(x: x * 0.48, y: -h - arc))
        page.addQuadCurve(to: CGPoint(x: x, y: h - 8 - lift), control: CGPoint(x: x * 1.03, y: -lift))
        page.addQuadCurve(to: CGPoint(x: 0, y: h), control: CGPoint(x: x * 0.48, y: h - arc))
        page.closeSubpath()
        return page
    }

    private func paint(_ shape: CGPath, _ colors: [Int]) {
        at(0, 0) {
            c.addPath(shape)
            c.clip()
            gradient(shape.boundingBox.minY, shape.boundingBox.maxY, colors)
        }
    }

    private func ruling(_ side: Double, width: Double, arc: Double, lift: Double = 0) {
        // Quadratic page surface sampled along a few short, purely decorative rules.
        for row in 0...3 {
            let path = CGMutablePath()
            for i in 3...(row == 3 ? 11 : 17) {
                let u = Double(i) / 20
                let y = Double(row * 17 - 26) - 2 * (1 - u) * u * arc - u * u * (8 + lift)
                let q = CGPoint(x: width * side * u, y: y)
                if i == 3 { path.move(to: q) } else { path.addLine(to: q) }
            }
            stroke(path, color(row == 0 ? 0xd47a42 : 0xb99b81, 0.85), row == 0 ? 6 : 4)
        }
    }

    private func writeCheck(_ p: Pose) {
        let a = ease(p.check, 0, 0.39)
        let b = ease(p.check, 0.39, 0.61)
        let corner = CGPoint(x: 25 + a * 21, y: -13 + a * 20)
        let end = CGPoint(x: corner.x + 43 * b, y: corner.y - 48 * b)
        if p.check > 0 {
            let tick = CGMutablePath()
            tick.move(to: CGPoint(x: 25, y: -13))
            tick.addLine(to: corner)
            tick.addLine(to: end)
            stroke(tick, color(0x008654), 13)
        }
        // The nib follows the actual stroke, then lifts and rests to the side.
        let x = end.x + p.penLift * 16
        let y = end.y - p.penLift * 16
        at(x, y, (look.soft ? -0.66 : -0.91) + p.check * (look.soft ? 0.04 : 0.25)) {
            shadow(3, 0.38) {
                line(color(0x21233f), 6, (1, 0), (21, 0))
                line(color(0xfab447), 12, (10, 0), (34, 0))
                line(color(0x2f365b), 18, (22, 0), (91, 0))
                line(color(0x6f7ca0), 4, (25, -4), (78, -4))
                line(color(0xffc054), 6, (84, -7), (84, 7))
            }
        }
        hand(x + 39, y - 13, 82, 81, -0.24)
    }
}
