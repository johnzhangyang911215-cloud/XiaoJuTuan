import AppKit
import ImageIO

func color(_ hex: Int, _ opacity: Double = 1) -> NSColor {
    NSColor(
        srgbRed: Double(hex >> 16) / 255, green: Double(hex >> 8 & 255) / 255,
        blue: Double(hex & 255) / 255, alpha: opacity)
}

extension SisterState {
    var title: String {
        switch self {
        case .idle: return localized("待机", "Ready")
        case .running: return localized("工作中", "Working")
        case .input: return localized("等输入", "Input")
        case .approval: return localized("待审批", "Approval")
        case .done: return localized("已完成", "Done")
        case .failed: return localized("任务出错", "Error")
        case .interrupted: return localized("已中断", "Stopped")
        case .offline: return localized("已断连", "Offline")
        case .unknown: return localized("无数据", "No data")
        }
    }
    var tint: Int {
        switch self {
        case .idle: return 0x9eb5ff
        case .running: return 0xffc24c
        case .input: return 0xff9366
        case .approval: return 0xff534e
        case .done: return 0x4be5a3
        default: return 0xbac2d2
        }
    }
}

final class SisterRenderer {
    let shell, palm, feet, journal: CGImage
    private let sleeve: CGImage?
    let art: URL
    let look: SisterLook
    let ink = color(0x291d32)
    var c: CGContext { NSGraphicsContext.current!.cgContext }

    init(art: URL, look: SisterLook = .mochi) throws {
        self.art = art
        self.look = look
        let sourceDir = look.soft ? art.appendingPathComponent(look.rawValue) : art
        func read(_ name: String) throws -> CGImage {
            let url = sourceDir.appendingPathComponent(name + ".png")
            guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
                let image = CGImageSourceCreateImageAtIndex(
                    source, 0,
                    [kCGImageSourceShouldCacheImmediately: true] as CFDictionary)
            else {
                throw CocoaError(.fileReadCorruptFile, userInfo: [NSFilePathErrorKey: url.path])
            }
            return image
        }
        shell = try read("shell")
        palm = try read("hand")
        feet = try read("feet")
        journal = try read("journal")
        sleeve = look == .mochi ? try read("sleeve") : nil
    }

    // Top left origin, 420 design units. All transforms are joint-local.
    static func captionHeight(width: CGFloat, meters: Bool, local: Bool = false) -> CGFloat {
        let base: CGFloat = meters ? (width < 150 ? 52 : 58) : (width < 150 ? 24 : 28)
        return base + (local ? (width < 150 ? 14 : 16) : 0)
    }

    func draw(
        _ pose: Pose, size: CGSize, load: MachineLoad? = nil, application: DesktopPresence? = nil,
        code: CodeSignal? = nil, trackCode: Bool = true, chat: ChatSignal? = nil
    ) {
        drawCharacter(pose, width: size.width)
        caption(pose.state, size, load, application, code, trackCode, chat)
    }

    func drawCharacter(_ pose: Pose, width: CGFloat) {
        at(0, 0, scale: width / 420) {
            c.interpolationQuality = .high
            character(pose)
        }
    }

    private func character(_ p: Pose) {
        if let sleeve {
            drawMochi(p, sleeve: sleeve)
            return
        }
        if look.soft {
            drawSoftRobot(p)
            return
        }
        let h = 198 + p.breathe * 2.8 - 4 * p.lift + (p.quiet ? 4 : 0)
        let tilt = p.quiet ? 0.05 : p.tilt * 0.74
        ellipse(210, 381, 143, 9, color(0x2c1b32, 0.14))
        for side in [-1.0, 1.0] {
            ellipse(206 + 84 * side, 379, 50, 6, color(0x2d1129, 0.28))
        }
        sprite(feet, 210, 338, 420, 420)
        at(210, h, tilt) {
            shadow(5, 0.32) { sprite(shell, 0, 0, 420, 420) }
            if look == .gentle { softFace(p) } else { face(p) }
        }
        if p.openBook {
            at(205, 278 + p.breathe * 1.7, -0.016, scale: 0.91) {
                openJournal(p)
            }
        } else {
            let hug = p.quiet ? 4.0 : 0
            at(204, 273 + hug + 2 * p.breathe - 3 * p.lift, p.quiet ? 0.06 : -0.086) {
                forearm((-145, -35), (-73, -4))
                forearm((155, -27), (74, 3))
                shadow(7, 0.46) { sprite(journal, 0, 0, 178, 152) }
                hand(-73, -4, 82, 80, 0.20)
                hand(74, 3, 82, 80, -0.18)
            }
        }
        if p.waiting || p.quiet { prompt(p) }
    }

    func forearm(_ shoulder: Point, _ grip: Point) {
        let elbow = (shoulder.0 * 0.88, grip.1 + 6)
        shadow(4, 0.41) {
            curve(color(0x97361b), 40, shoulder, elbow, grip)
            curve(color(0xec6524), 35, shoulder, elbow, grip)
            curve(color(0xff9044), 24, (shoulder.0, shoulder.1 - 4), (elbow.0, elbow.1 - 4), grip)
            curve(color(0xffb16c, 0.86), 6, (shoulder.0, shoulder.1 - 12), (elbow.0, elbow.1 - 13), grip)
        }
    }

    func hand(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ angle: Double) {
        at(x, y, angle) {
            if x > 0 { c.scaleBy(x: -1, y: 1) }
            shadow(4, 0.48) { sprite(palm, 0, 0, w, h) }
        }
    }

    private func face(_ p: Pose) {
        at(-6 + p.lookX, -38 + p.lookY + 3 * p.lift) {
            for side in [-1.0, 1.0] {
                let x = 64 * side
                let cheek = NSBezierPath(
                    roundedRect: CGRect(x: 98 * side - 16, y: 20, width: 32, height: 11),
                    xRadius: 3, yRadius: 3)
                color(0xc92734, p.quiet ? 0.19 : 0.46).setFill()
                cheek.fill()
                line(color(0xffb68a, 0.77), 3.5, (98 * side - 10, 23), (98 * side - 3, 23))
                at(x, 0) {
                    eye(p, side)
                    let brow = -30 - 7 * p.lift
                    let concern = p.quiet || p.waiting ? 5.5 : -1.6
                    line(color(0x6e2c22), 5.2, (-12 * side, brow - concern), (13 * side, brow + concern * 0.65))
                }
            }
            if p.waiting {
                ellipse(0, 29, 6, 5 + 2 * p.lift, ink)
            } else if p.quiet {
                curve(ink, 5.5, (-11, 30), (0, 22), (11, 30))
            } else {
                let smile = p.state == .done ? 14 * p.check : p.state == .idle ? 7.0 : 1.0
                curve(ink, 5.5, (-12, 28), (0, 28 + smile), (12, 27 - smile * 0.22))
            }
        }
    }

    private func eye(_ p: Pose, _ side: Double) {
        let blink = p.closedEyes ? 1 : p.blink
        let height = (p.waiting ? 37 + 12 * p.lift : p.state == .running ? 32.0 : 39.0) * (1 - blink)
        let top = 1 - height / 2
        if height > 2 {
            at(0, 0) {
                let box = CGRect(x: -16, y: top, width: 32, height: height)
                let lens = CGPath(roundedRect: box, cornerWidth: 4, cornerHeight: 4, transform: nil)
                c.addPath(lens)
                c.clip()
                gradient(top, top + height, [0x261925, 0x181122, 0x66312f])
                let ex = p.lookX * 0.68
                let ey = p.lookY * 0.49
                ellipse(ex, ey - 1, 14, 18, color(0x1a1223))
                if height > 11 {
                    c.setFillColor(color(0xfff8e6).cgColor)
                    c.fill(CGRect(x: ex - 10, y: ey - 10, width: 9, height: 9))
                    c.fill(CGRect(x: ex + 4, y: ey + 4, width: 4, height: 4))
                }
            }
        }
        line(ink, 6.5, (-15 * side, top), (22 * side, top))
        line(ink, 6, (21 * side, top), (25 * side, top - 6))
    }

    func prompt(_ p: Pose) {
        let r = p.waiting ? 44.0 : 41.0
        let tone = p.review ? 0x3c5bc9 : p.state == .input ? 0xde5626 : p.state == .approval ? 0xe32540 : 0x4b526b
        at(353, 61 - 2 * p.pulse, 0, scale: 1 + 0.035 * p.pulse) {
            let shape = CGMutablePath()
            shape.addEllipse(in: CGRect(x: -r, y: -r, width: 2 * r, height: 2 * r))
            shape.move(to: CGPoint(x: -r * 0.42, y: r * 0.77))
            shape.addLine(to: CGPoint(x: -r * 0.04, y: r * 0.88))
            shape.addLine(to: CGPoint(x: -r * 0.69, y: r * 1.21))
            shape.closeSubpath()
            shadow(4, 0.4) {
                c.setStrokeColor(NSColor.white.cgColor)
                c.setLineWidth(10)
                c.setLineJoin(.round)
                c.addPath(shape)
                c.strokePath()
            }
            c.setFillColor(color(tone).cgColor)
            c.addPath(shape)
            c.fillPath()
            switch p.state {
            case .input:
                let q = CGMutablePath()
                q.move(to: CGPoint(x: -14, y: -13))
                q.addCurve(
                    to: CGPoint(x: 15, y: -14), control1: CGPoint(x: -12, y: -32),
                    control2: CGPoint(x: 15, y: -32))
                q.addCurve(
                    to: CGPoint(x: 0, y: 7), control1: CGPoint(x: 15, y: -3),
                    control2: CGPoint(x: 0, y: -3))
                stroke(q, .white, 10)
                ellipse(0, 24, 6, 6, .white)
            case .approval:
                line(.white, 13, (0, -24), (0, 6))
                ellipse(0, 24, 7, 7, .white)
            case .failed:
                for side in [-1.0, 1.0] { line(.white, 10, (side * 15, -15), (-side * 15, 15)) }
            case .interrupted:
                for x in [-10.0, 10.0] { line(.white, 10, (x, -16), (x, 16)) }
            case .offline:
                curve(.white, 6.6, (-24, -9), (0, -30), (24, -9))
                curve(.white, 6.6, (-15, 2), (0, -11), (15, 2))
                ellipse(0, 15, 5, 5, .white)
                line(color(tone), 13, (-19, -21), (19, 20))
                line(.white, 6, (-19, -21), (19, 20))
            default:
                for x in [-18.0, 0, 18] { ellipse(x, 0, 5, 5, .white) }
            }
        }
    }

    private func caption(
        _ state: SisterState, _ size: CGSize, _ load: MachineLoad?, _ app: DesktopPresence?,
        _ code: CodeSignal?, _ trackCode: Bool, _ chat: ChatSignal?
    ) {
        let small = size.width < 150
        let font = NSFont.systemFont(ofSize: small ? 11 : size.width < 190 ? 12 : 13, weight: .semibold)
        let lineHeight = small ? 23.0 : 26.0
        let secondLine = app == nil ? 0.0 : (small ? 14.0 : 16.0)
        let titleHeight = lineHeight + secondLine
        let focus = app == .open && trackCode && code != .noSession ? code : nil
        let setup = chat == .needsAccess && (focus == nil || focus == .idle || focus == .lastIdle)
        let showChat = app == .open && (chat?.hasPriority(over: focus) == true || setup)
        let prefix = app == nil ? localized("演示  ", "Demo  ") : showChat ? "Chat  " : focus == nil ? "Claude  " : "Code  "
        let title = (showChat ? chat?.title : focus?.title) ?? app?.title ?? state.title
        let text = NSMutableAttributedString(
            string: prefix, attributes: [.font: font, .foregroundColor: color(app == nil ? 0xbec1d1 : 0xffbd90)])
        text.append(
            NSAttributedString(
                string: title, attributes: [.font: font, .foregroundColor: NSColor.white]))
        let metrics = text.size()
        let w =
            load == nil && app == nil ? ceil(metrics.width) + 35 : min(size.width - 4, size.width < 190 ? 148 : 164)
        let h = load == nil ? titleHeight : Self.captionHeight(width: size.width, meters: true, local: app != nil) - 3
        let box = CGRect(
            x: floor((size.width - w) / 2), y: size.height - h - (load == nil ? 1 : 2),
            width: w, height: h)
        let pill = NSBezierPath(roundedRect: box, xRadius: lineHeight / 2, yRadius: lineHeight / 2)
        color(0x1b1c32, 0.96).setFill()
        pill.fill()
        color(0xffffff, 0.35).setStroke()
        pill.lineWidth = 1
        pill.stroke()
        let left = floor(box.midX - (metrics.width + 13) / 2)
        let midY = box.minY + lineHeight * 0.5
        let dot = showChat ? (setup ? 0xffbc72 : state.tint) : focus == .otherWait ? 0x8eaaff
            : app == nil || focus != nil ? state.tint : (app == .open ? 0xff9c62 : 0xbac2d2)
        ellipse(left + 3.5, midY, 3.7, 3.7, color(dot))
        text.draw(at: CGPoint(x: left + 13, y: midY - metrics.height / 2))
        if let app {
            let secondary: String
            if showChat {
                if setup { secondary = localized("点我开启辅助功能", "Click for access") }
                else if focus == .lastIdle { secondary = localized("Code · 已接入", "Code · Linked") }
                else if let focus { secondary = "Code · " + focus.title }
                else { secondary = localized("Claude · 本机", "Claude · Local") }
            } else if let chat, app == .open {
                secondary = "Chat · " + chat.title
            } else {
                switch focus {
                case .lastIdle: secondary = localized("上次记录 · 空闲", "Last seen idle")
                case .unreported: secondary = localized("任务状态未知", "Activity unknown")
                case nil: secondary = !trackCode ? localized("任务检测已关", "Tracking off") : app == .open ? localized("Code 暂无信号", "No Code signal") : localized("等待本机 Code", "Waiting for Code")
                default: secondary = localized("Claude · 本机", "Claude · Local")
                }
            }
            let detail = NSAttributedString(
                string: secondary,
                attributes: [
                    .font: NSFont.systemFont(ofSize: small ? 10 : 11, weight: .medium),
                    .foregroundColor: color(0xc5c8db),
                ])
            let y = box.minY + lineHeight + (secondLine - detail.size().height) / 2 - 2
            detail.draw(at: CGPoint(x: round(box.midX - detail.size().width / 2), y: round(y)))
        }
        if let load {
            let meterFont = NSFont.monospacedDigitSystemFont(
                ofSize: small ? 9.5 : size.width < 190 ? 10.5 : 11.5, weight: .semibold)
            let row = CGRect(
                x: box.minX + 4, y: box.minY + titleHeight,
                width: box.width - 8, height: h - titleHeight)
            meter("CPU", load.cpu, in: row, side: 0.25, tint: color(0x81dcff), font: meterFont)
            meter(localized("内存", "RAM"), load.ram, in: row, side: 0.75, tint: color(0xceb8ff), font: meterFont)
        }
    }

    private func meter(
        _ label: String, _ amount: Int?, in row: CGRect, side: Double,
        tint: NSColor, font: NSFont
    ) {
        let midX = row.minX + row.width * side
        let text = NSAttributedString(
            string: label + " " + MachineLoad.percent(amount),
            attributes: [.font: font, .foregroundColor: tint])
        let track = CGRect(x: midX - row.width * 0.20, y: row.maxY - 8, width: row.width * 0.40, height: 3)
        text.draw(at: CGPoint(x: round(midX - text.size().width / 2), y: track.minY - text.size().height - 2))
        let rail = NSBezierPath(roundedRect: track, xRadius: 1.5, yRadius: 1.5)
        color(0xffffff, 0.19).setFill()
        rail.fill()
        guard let amount, amount > 0 else { return }
        let part = CGRect(
            x: track.minX, y: track.minY, width: track.width * Double(amount) / 100, height: track.height)
        tint.setFill()
        NSBezierPath(roundedRect: part, xRadius: min(1.5, part.width / 2), yRadius: 1.5).fill()
    }

    func at(_ x: Double, _ y: Double, _ angle: Double = 0, scale: Double = 1, _ draw: () -> Void) {
        c.saveGState()
        c.translateBy(x: x, y: y)
        c.rotate(by: angle)
        c.scaleBy(x: scale, y: scale)
        draw()
        c.restoreGState()
    }

    func shadow(_ radius: Double, _ alpha: Double, _ draw: () -> Void) {
        c.saveGState()
        let unit = hypot(c.ctm.a, c.ctm.b)
        c.setShadow(
            offset: CGSize(width: 0, height: -radius * unit * 0.62), blur: radius * unit,
            color: color(0x3c152a, alpha).cgColor)
        draw()
        c.restoreGState()
    }

    func sprite(_ image: CGImage, _ x: Double, _ y: Double, _ w: Double, _ h: Double, angle: Double = 0) {
        at(x, y, angle) {
            c.scaleBy(x: 1, y: -1)
            c.draw(image, in: CGRect(x: -w / 2, y: -h / 2, width: w, height: h))
        }
    }

    func ellipse(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double, _ fill: NSColor) {
        c.setFillColor(fill.cgColor)
        c.fillEllipse(in: CGRect(x: x - rx, y: y - ry, width: 2 * rx, height: 2 * ry))
    }

    func stroke(_ path: CGPath, _ col: NSColor, _ width: Double) {
        c.setLineCap(.round)
        c.setLineJoin(.round)
        c.setLineWidth(width)
        c.setStrokeColor(col.cgColor)
        c.addPath(path)
        c.strokePath()
    }

    typealias Point = (Double, Double)
    func line(_ col: NSColor, _ width: Double, _ a: Point, _ b: Point) {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: a.0, y: a.1))
        path.addLine(to: CGPoint(x: b.0, y: b.1))
        stroke(path, col, width)
    }

    func curve(_ col: NSColor, _ width: Double, _ a: Point, _ b: Point, _ d: Point) {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: a.0, y: a.1))
        path.addQuadCurve(to: CGPoint(x: d.0, y: d.1), control: CGPoint(x: b.0, y: b.1))
        stroke(path, col, width)
    }

    func gradient(_ y0: Double, _ y1: Double, _ colors: [Int]) {
        let stops = colors.map { color($0).cgColor } as CFArray
        let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: stops, locations: nil)!
        c.drawLinearGradient(
            gradient, start: CGPoint(x: 0, y: y0), end: CGPoint(x: 0, y: y1),
            options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    }
}
