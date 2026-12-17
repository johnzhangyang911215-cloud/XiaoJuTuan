import AppKit

extension SisterRenderer {
    // The spine is nearest the viewer. Paper faces the reader, behind the
    // boards. Her right hand (screen left) starts each turn.
    func openJournal(_ p: Pose) {
        let rise = sin(.pi * p.page)
        let done = p.state == .done
        let start = rise * (1 - ease(p.page, 0.42, 0.86))
        let land = rise * ease(p.page, 0.25, 0.73)
        let left = (-115 + 22 * start, 9 - 44 * start)
        let right = (115 - 7 * land, 10 - 18 * land)
        if !look.soft {
            forearm((-158, -40), left)
            forearm((168, -40), done ? (129, -28 - 39 * p.check) : right)
        }
        // The page block peeks above the binding. No front-facing lines of text.
        for side in [-1.0, 1.0] {
            at(0, 0) {
                c.scaleBy(x: side, y: 1)
                let edge = CGMutablePath()
                edge.move(to: CGPoint(x: 0, y: -40))
                edge.addQuadCurve(to: CGPoint(x: 106, y: -66), control: CGPoint(x: 43, y: -71))
                edge.addQuadCurve(to: CGPoint(x: 114, y: -55), control: CGPoint(x: 114, y: -66))
                edge.addLine(to: CGPoint(x: 109, y: -27))
                edge.addLine(to: CGPoint(x: 0, y: -24))
                edge.closeSubpath()
                stroke(edge, color(0x744734, 0.72), 3.6)
                paint(edge, [0xfffdf0, 0xffebc0, 0xe2ae70])
                curve(color(0xc58d58, 0.65), 1.8, (5, -37), (49, -62), (111, -61))
                curve(color(0xfffdf0), 2.0, (5, -42), (47, -70), (104, -65))
            }
        }
        if rise > 0.001 { turningLeaf(p.page, rise) }

        // A folded cloth cover, two independently lit boards, a rounded spine
        // and the little gold emblem from her closed journal.
        shadow(7, 0.40) {
            line(color(0x922b2c), 14, (-41, 36), (-44, 67))
            line(color(0xf85936), 10, (-41, 36), (-44, 66))
            for side in [-1.0, 1.0] {
                at(0, 0) {
                    c.scaleBy(x: side, y: 1)
                    let board = CGMutablePath()
                    board.move(to: CGPoint(x: 0, y: -36))
                    board.addLine(to: CGPoint(x: 108, y: -57))
                    board.addQuadCurve(to: CGPoint(x: 119, y: -47), control: CGPoint(x: 120, y: -59))
                    board.addLine(to: CGPoint(x: 116, y: 34))
                    board.addQuadCurve(to: CGPoint(x: 107, y: 45), control: CGPoint(x: 116, y: 43))
                    board.addLine(to: CGPoint(x: 0, y: 59))
                    board.closeSubpath()
                    stroke(board, color(0x222a4a), 6)
                    paint(board, side > 0 ? [0x809ac3, 0x456087, 0x26385e] : [0x5e7ba7, 0x364e76, 0x202f50])
                    line(color(0xc7daf7, 0.71), 3, (7, -35), (107, -55))
                    line(color(0xa4bcdf, 0.35), 2, (15, 51), (103, 40))
                    line(color(0x152344, 0.32), 4, (12, -31), (12, 53))
                    line(color(0x9fbade, 0.48), 2, (15, -31), (15, 51))
                }
            }
        }
        line(color(0x172943), 17, (0, -30), (0, 52))
        line(color(0x3e527c), 14, (0, -31), (0, 52))
        line(color(0x90acce, 0.78), 3.4, (-3, -31), (-3, 52))
        for y in [-17.0, 38.0] {
            line(color(0xf2bf64), 5, (-6, y), (6, y))
            line(color(0xffeda6), 1.6, (-5, y - 1), (2, y - 1))
        }
        if !done {
            at(56, 0, -0.11) {
                star(0, 0, 23)
                star(26, -23, 8.4)
            }
        }
        hand(left.0, left.1, 78, 83, 0.19 + 0.41 * start)
        if done {
            // A separate sticker makes the simulated check legible on the outside.
            at(57, -4, -0.08) {
                let label = CGPath(roundedRect: CGRect(x: -43, y: -36, width: 86, height: 79),
                                   cornerWidth: 12, cornerHeight: 12, transform: nil)
                shadow(3, 0.28) { paint(label, [0xffffef, 0xffebbf]) }
            }
            writeCheck(p)
        } else {
            hand(right.0, right.1, 78, 83, -0.19 - 0.24 * land)
        }
    }

    private func turningLeaf(_ phase: Double, _ lift: Double) {
        // Project the curling top edge around the spine. The near cover
        // occludes its lower half as it crosses from the reader's right to left.
        let tip = -106 * cos(.pi * phase)
        let paper = CGMutablePath()
        paper.move(to: CGPoint(x: 0, y: -40))
        let leading = CGPoint(x: tip, y: -65 - 29 * lift)
        // Keep the two boundaries on the same side of the hinge all the
        // way to the edge-on frame. A fixed sideways offset twists the tip.
        let control = CGPoint(x: (0.52 - 0.14 * lift) * tip, y: -69 - 13 * lift)
        paper.addQuadCurve(to: leading, control: control)
        paper.addQuadCurve(to: CGPoint(x: tip * 0.93, y: -30),
                           control: CGPoint(x: tip * (1.06 + 0.22 * lift), y: -60 - 14 * lift))
        paper.addLine(to: CGPoint(x: 0, y: -23))
        paper.closeSubpath()
        shadow(4, 0.23) {
            stroke(paper, color(0xb77549), 3)
            paint(paper, [0xfffffb, 0xffefcc, 0xd6a15e])
        }
        curve(color(0xfffdf4), 2.4, (0, -40), (control.x, control.y), (leading.x, leading.y))
    }

    private func star(_ x: Double, _ y: Double, _ radius: Double) {
        at(x, y) {
            let points = [(0.0,-1.19), (0.26,-0.26), (1.0,0.0), (0.26,0.25),
                          (0.0,1.22), (-0.26,0.25), (-1.0,0.0), (-0.26,-0.26)]
            let path = CGMutablePath()
            path.move(to: CGPoint(x: 0, y: -radius * 1.19))
            for (a,b) in points.dropFirst() { path.addLine(to: CGPoint(x: a * radius, y: b * radius)) }
            path.closeSubpath()
            shadow(2, 0.37) {
                paint(path, [0xfff6c0, 0xffdc69, 0xf78d23])
            }
        }
    }

    private func paint(_ shape: CGPath, _ colors: [Int]) {
        at(0, 0) {
            c.addPath(shape)
            c.clip()
            gradient(shape.boundingBox.minY, shape.boundingBox.maxY, colors)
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
