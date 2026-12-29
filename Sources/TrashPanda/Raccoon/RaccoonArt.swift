import SwiftUI

/// One frame of the raccoon. Every value is a muscle; `RaccoonRig` decides where they go.
struct RaccoonPose {
    /// 0 = only eyes above the rim, 1 = leaning right out of the can.
    var rise: CGFloat = 0
    /// Gaze, -1...1 on each axis.
    var lookX: CGFloat = 0
    var lookY: CGFloat = 0
    /// Upper eyelid, 0 = open, 1 = shut.
    var lid: CGFloat = 0
    /// Eyelid slant. Positive is a scowl.
    var angry: CGFloat = 0.6
    var mouth: CGFloat = 0
    var earLeft: CGFloat = 0
    var earRight: CGFloat = 0
    var squash: CGFloat = 0
    /// Cheeks full of junk.
    var puff: CGFloat = 0
    var tilt: CGFloat = 0
    var pupil: CGFloat = 1
    var happy: CGFloat = 0
}

/// Headwear, unlocked by rank.
enum RaccoonHat: String {
    case none, bottleCap, cone, crown
}

/// Draws the raccoon in a 240 × 270 box. Pure function of the pose, so it can be used live or as a still.
enum RaccoonArt {
    static let box = CGSize(width: 240, height: 270)

    private static let fur = TPTheme.fixed(0x211C1E)
    private static let furLight = TPTheme.fixed(0x3A3234)
    private static let mask = TPTheme.fixed(0x0B090A)
    private static let silver = TPTheme.fixed(0xC9C2BC)
    private static let cream = TPTheme.fixed(0xECE6DF)
    private static let earInner = TPTheme.fixed(0x4A3D3F)

    /// Where food should land, in box coordinates.
    static func mouthPoint(_ p: RaccoonPose) -> CGPoint {
        CGPoint(x: 120 + p.lookX * 11, y: 146 - 54 * p.rise + 44 + p.lookY * 6)
    }

    static func draw(_ base: GraphicsContext, pose p: RaccoonPose, hat: RaccoonHat = .none) {
        let cx: CGFloat = 120
        let rimY: CGFloat = 158

        // Inside of the can
        base.fill(ellipse(cx, rimY, 88, 17), with: .color(TPTheme.fixed(0x6D6C72)))
        base.fill(ellipse(cx, rimY + 4, 84, 18), with: .color(TPTheme.fixed(0x0D0C0D)))

        // Everything on the raccoon is hidden below the front lip.
        var g = base
        g.clip(to: Path { b in
            b.m(-60, -80); b.l(300, -80); b.l(300, rimY); b.l(cx + 81, rimY)
            b.c(cx + 81, rimY + 18, cx - 81, rimY + 18, cx - 81, rimY)
            b.l(-60, rimY); b.closeSubpath()
        })
        g.translateBy(x: cx + p.lookX * 4, y: 146 - 54 * p.rise + p.lookY * 2)
        g.rotate(by: .radians(Double(p.tilt)))
        g.scaleBy(x: 1 + p.squash * 0.10, y: 1 - p.squash * 0.12)

        drawBody(g)
        drawEar(g, side: -1, angle: p.earLeft)
        drawEar(g, side: 1, angle: p.earRight)
        drawHead(g, puff: p.puff * 9)
        let faceX = p.lookX * 5
        let faceY = p.lookY * 4
        drawMask(g, x: faceX, y: faceY)
        drawEye(g, side: -1, x: faceX * 1.2, y: faceY * 1.2, p)
        drawEye(g, side: 1, x: faceX * 1.2, y: faceY * 1.2, p)
        drawMuzzle(g, x: faceX * 1.5, y: faceY * 1.4, p)
        drawHat(g, hat)

        drawCan(base, cx: cx, rimY: rimY)
        drawPaw(base, side: -1, cx: cx, rimY: rimY)
        drawPaw(base, side: 1, cx: cx, rimY: rimY)
    }

    // MARK: Parts

    private static func drawBody(_ g: GraphicsContext) {
        g.fill(Path { b in
            b.m(-44, 30); b.c(-62, 60, -66, 100, -62, 140); b.l(62, 140); b.c(66, 100, 62, 60, 44, 30); b.closeSubpath()
        }, with: .color(fur))
        g.fill(Path { b in
            b.m(-22, 46); b.c(-34, 70, -34, 100, -28, 140); b.l(28, 140); b.c(34, 100, 34, 70, 22, 46); b.closeSubpath()
        }, with: .color(TPTheme.fixed(0x3D3536)))
    }

    private static func drawEar(_ base: GraphicsContext, side: CGFloat, angle: CGFloat) {
        var g = base
        g.scaleBy(x: side, y: 1)
        g.translateBy(x: 40, y: -34)
        g.rotate(by: .radians(Double(angle)))
        g.fill(Path { b in
            b.m(-24, 4); b.c(-20, -20, -4, -38, 14, -37); b.c(33, -35, 36, -6, 24, 22); b.closeSubpath()
        }, with: .color(fur))
        g.fill(Path { b in
            b.m(-10, 0); b.c(-8, -15, 2, -28, 13, -27); b.c(26, -25, 27, -6, 17, 10); b.closeSubpath()
        }, with: .color(silver))
        g.fill(Path { b in
            b.m(-5, 2); b.c(-3, -11, 4, -21, 12, -20); b.c(21, -18, 21, -4, 14, 9); b.closeSubpath()
        }, with: .color(earInner))
    }

    private static func drawHead(_ g: GraphicsContext, puff: CGFloat) {
        let head = Path { b in
            b.m(0, -50)
            b.c(30, -51, 54, -38, 62, -16)
            b.c(66, -5, 74, 2, 88, 8)
            b.c(82, 13, 78, 14, 74, 15)
            b.c(78, 20, 79, 24, 80, 29)
            b.c(70 + puff, 30, 62 + puff, 34, 54 + puff, 40)
            b.c(40, 54, 20, 60, 0, 60)
            b.c(-20, 60, -40, 54, -54 - puff, 40)
            b.c(-62 - puff, 34, -70 - puff, 30, -80, 29)
            b.c(-79, 24, -78, 20, -74, 15)
            b.c(-78, 14, -82, 13, -88, 8)
            b.c(-74, 2, -66, -5, -62, -16)
            b.c(-54, -38, -30, -51, 0, -50)
            b.closeSubpath()
        }
        let shade = Gradient(stops: [.init(color: furLight, location: 0), .init(color: fur, location: 0.55), .init(color: fur, location: 1)])
        g.fill(head, with: .linearGradient(shade, startPoint: CGPoint(x: 0, y: -50), endPoint: CGPoint(x: 0, y: 60)))
    }

    private static func drawMask(_ base: GraphicsContext, x: CGFloat, y: CGFloat) {
        for side in [CGFloat(-1), CGFloat(1)] {
            var g = base
            g.translateBy(x: x, y: y)
            g.scaleBy(x: side, y: 1)
            g.fill(Path { b in
                b.m(9, -10); b.c(16, -30, 40, -34, 58, -12); b.c(64, -3, 72, 4, 82, 8)
                b.c(70, 14, 58, 12, 50, 6); b.c(38, -8, 24, -12, 9, -4); b.closeSubpath()
            }, with: .color(silver))
            g.fill(Path { b in
                b.m(5, 2); b.c(12, -16, 36, -18, 50, -2); b.c(58, 8, 62, 14, 70, 20)
                b.c(58, 30, 34, 30, 20, 24); b.c(10, 20, 4, 12, 5, 2); b.closeSubpath()
            }, with: .color(mask))
        }
    }

    private static func drawEye(_ base: GraphicsContext, side: CGFloat, x: CGFloat, y: CGFloat, _ p: RaccoonPose) {
        var g = base
        g.translateBy(x: x + side * 30, y: y + 5)

        if p.lid > 0.86 {
            let lash = Path { b in b.m(-11, 2); b.c(-6, 8, 6, 8, 11, 2) }
            g.stroke(lash, with: .color(silver), style: StrokeStyle(lineWidth: 2.6, lineCap: .round))
            return
        }

        var eye = g
        eye.clip(to: ellipse(0, 0, 15, 13.5))
        let glow = Gradient(colors: [TPTheme.fixed(0x9DFF1F), TPTheme.fixed(0x4FD10A)])
        eye.fill(ellipse(0, 0, 15, 13.5), with: .linearGradient(glow, startPoint: CGPoint(x: 0, y: -13), endPoint: CGPoint(x: 0, y: 13)))
        let px = p.lookX * 6.5
        let py = p.lookY * 5
        eye.fill(ellipse(px, py, 6.6 * p.pupil, 7.4 * p.pupil), with: .color(TPTheme.soot))
        eye.fill(ellipse(px - 2.4, py - 3, 2.3, 2.3), with: .color(.white))

        let slant = p.angry * 7 * side * 1.32
        let top = -15 + p.lid * 34 + max(0, p.angry) * 5
        eye.fill(Path { b in
            b.m(-22, -24); b.l(22, -24); b.l(22, top - slant); b.l(-22, top + slant); b.closeSubpath()
        }, with: .color(mask))
        if p.happy > 0.02 {
            eye.fill(ellipse(0, 26 - p.happy * 13, 21, 15), with: .color(mask))
        }
        // Hides the glow that antialiasing leaves around the covered part
        g.stroke(ellipse(0, 0, 15, 13.5), with: .color(mask), lineWidth: 1.8)
    }

    private static func drawMuzzle(_ base: GraphicsContext, x: CGFloat, y: CGFloat, _ p: RaccoonPose) {
        let m = p.mouth
        let puff = p.puff * 4.5
        var g = base
        g.translateBy(x: x, y: y + 30 - 6 * m)

        if m > 0.02 {
            g.fill(Path { b in
                b.m(-17 - 8 * m, 4)
                b.c(-19 - 13 * m, 14 + 44 * m, 19 + 13 * m, 14 + 44 * m, 17 + 8 * m, 4)
                b.closeSubpath()
            }, with: .color(cream))
            let hole = Path { b in
                b.m(-14 - 6 * m, 6)
                b.c(-15 - 10 * m, 9 + 40 * m, 15 + 10 * m, 9 + 40 * m, 14 + 6 * m, 6)
                b.closeSubpath()
            }
            var inside = g
            inside.clip(to: hole)
            inside.fill(hole, with: .color(TPTheme.fixed(0x5A0F1C)))
            inside.fill(ellipse(0, 10 + 31 * m, 12 + 3 * m, 11 * m + 1), with: .color(TPTheme.fixed(0xFF6F7D)))
            for s in [CGFloat(-1), CGFloat(1)] {
                inside.fill(Path { b in
                    b.m(s * (13 + 4 * m), 5)
                    b.l(s * (10 + 3 * m), 7 + 9 * min(1, m * 1.5))
                    b.l(s * (6 + 2 * m), 5)
                    b.closeSubpath()
                }, with: .color(.white))
            }
        }

        g.fill(Path { b in
            b.m(0, -14)
            b.c(12, -14, 17, -4, 22, 2)
            b.c(27 + puff, 9, 20, 15, 10, 14)
            b.c(5, 14, 2, 12, 0, 9.5)
            b.c(-2, 12, -5, 14, -10, 14)
            b.c(-20, 15, -27 - puff, 9, -22, 2)
            b.c(-17, -4, -12, -14, 0, -14)
            b.closeSubpath()
        }, with: .color(cream))
        g.fill(Path { b in
            b.m(-9, -11); b.c(-6, -15, 6, -15, 9, -11); b.c(10, -6, 4, 0, 0, 1); b.c(-4, 0, -10, -6, -9, -11); b.closeSubpath()
        }, with: .color(mask))
        g.fill(ellipse(-3, -10, 2.6, 1.4), with: .color(.white.opacity(0.55)))

        if m <= 0.02 {
            let smile = Path { b in
                b.m(0, 1); b.l(0, 8); b.m(-9, 9); b.c(-6, 13, -2, 12, 0, 8); b.c(2, 12, 6, 13, 9, 9)
            }
            g.stroke(smile, with: .color(TPTheme.soot), style: StrokeStyle(lineWidth: 2, lineCap: .round))
        }
    }

    private static func drawHat(_ base: GraphicsContext, _ hat: RaccoonHat) {
        var g = base
        g.translateBy(x: 0, y: -46)
        switch hat {
        case .none:
            return
        case .bottleCap:
            g.rotate(by: .radians(0.16))
            // Crimped edge, then the flat top
            var skirt = Path()
            skirt.m(-27, -13)
            skirt.l(-27, 2)
            for i in 0..<9 {
                let x = -27 + CGFloat(i) * 6
                skirt.addQuadCurve(to: CGPoint(x: x + 6, y: 2), control: CGPoint(x: x + 3, y: 9))
            }
            skirt.l(27, -13)
            skirt.closeSubpath()
            g.fill(skirt, with: .color(TPTheme.fixed(0xB3261A)))
            g.fill(ellipse(0, -13, 27, 8), with: .color(TPTheme.fixed(0xE8402F)))
            g.fill(ellipse(0, -13, 17, 4.6), with: .color(TPTheme.fixed(0xFFF1E6)))
        case .cone:
            g.rotate(by: .radians(-0.10))
            g.fill(Path { b in b.m(-20, 2); b.l(-5, -46); b.c(-4, -50, 4, -50, 5, -46); b.l(20, 2); b.closeSubpath() }, with: .color(TPTheme.fixed(0xFF4D1C)))
            g.fill(Path { b in b.m(-14.6, -16); b.l(-10.6, -29); b.l(10.6, -29); b.l(14.6, -16); b.closeSubpath() }, with: .color(TPTheme.fixed(0xFFF8F0)))
            g.fill(Path(roundedRect: CGRect(x: -30, y: -1, width: 60, height: 8), cornerRadius: 4), with: .color(TPTheme.fixed(0xC93508)))
        case .crown:
            g.rotate(by: .radians(-0.08))
            let gold = Gradient(colors: [TPTheme.fixed(0xFFE27A), TPTheme.fixed(0xE8A200)])
            g.fill(Path { b in
                b.m(-28, 4); b.l(-33, -28); b.l(-15, -13); b.l(0, -36); b.l(15, -13); b.l(33, -28); b.l(28, 4)
                b.c(12, 9, -12, 9, -28, 4); b.closeSubpath()
            }, with: .linearGradient(gold, startPoint: CGPoint(x: 0, y: -36), endPoint: CGPoint(x: 0, y: 6)))
            for (x, y, c) in [(CGFloat(-33), CGFloat(-28), UInt32(0x8CF01E)), (0, -36, 0xFF6F7D), (33, -28, 0x8CF01E)] {
                g.fill(ellipse(x, y, 4.4, 4.4), with: .color(TPTheme.fixed(c)))
            }
        }
    }

    private static func drawCan(_ g: GraphicsContext, cx: CGFloat, rimY: CGFloat) {
        let left = CGPoint(x: cx - 88, y: 0)
        let right = CGPoint(x: cx + 88, y: 0)
        let steel = Gradient(stops: [
            .init(color: TPTheme.fixed(0x1D1C1F), location: 0), .init(color: TPTheme.fixed(0x57565C), location: 0.16),
            .init(color: TPTheme.fixed(0x3A393E), location: 0.30), .init(color: TPTheme.fixed(0x2A292D), location: 0.62),
            .init(color: TPTheme.fixed(0x4B4A50), location: 0.86), .init(color: TPTheme.fixed(0x19181A), location: 1)
        ])
        g.fill(Path { b in
            b.m(cx - 84, rimY + 4); b.c(cx - 84, rimY + 24, cx + 84, rimY + 24, cx + 84, rimY + 4)
            b.l(cx + 77, 254); b.c(cx + 75, 270, cx - 75, 270, cx - 77, 254); b.closeSubpath()
        }, with: .linearGradient(steel, startPoint: left, endPoint: right))

        for y in [CGFloat(196), CGFloat(246)] {
            let w = 84 - (y - 162) * 0.075
            g.stroke(Path { b in b.m(cx - w, y - 8); b.c(cx - w, y + 11, cx + w, y + 11, cx + w, y - 8) },
                     with: .color(.black.opacity(0.28)), lineWidth: 3)
        }

        let lip = Gradient(stops: [
            .init(color: TPTheme.fixed(0x3C3B40), location: 0), .init(color: TPTheme.fixed(0xA5A3AA), location: 0.20),
            .init(color: TPTheme.fixed(0x6B6A71), location: 0.45), .init(color: TPTheme.fixed(0x8B8990), location: 0.80),
            .init(color: TPTheme.fixed(0x36353A), location: 1)
        ])
        g.fill(Path { b in
            b.m(cx - 88, rimY); b.c(cx - 88, rimY + 23, cx + 88, rimY + 23, cx + 88, rimY)
            b.l(cx + 88, rimY + 9); b.c(cx + 88, rimY + 32, cx - 88, rimY + 32, cx - 88, rimY + 9); b.closeSubpath()
        }, with: .linearGradient(lip, startPoint: left, endPoint: right))
    }

    private static func drawPaw(_ base: GraphicsContext, side: CGFloat, cx: CGFloat, rimY: CGFloat) {
        var g = base
        g.translateBy(x: cx + side * 58, y: rimY + 9)
        g.scaleBy(x: side, y: 1)
        for i in 0..<4 {
            let k = CGFloat(i)
            let toe = ellipse(-13 + k * 8.6, 4 - abs(k - 1.5) * 1.2, 5.4, 10.5)
            g.fill(toe, with: .color(fur))
            g.stroke(toe, with: .color(TPTheme.fixed(0x4D4446)), lineWidth: 1.2)
        }
        g.fill(ellipse(0, -5, 18, 8.5), with: .color(fur))
    }

    static func ellipse(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: x - rx, y: y - ry, width: rx * 2, height: ry * 2))
    }
}

/// Short names keep the drawing readable: move, line, curve (control, control, end).
extension Path {
    mutating func m(_ x: CGFloat, _ y: CGFloat) { move(to: CGPoint(x: x, y: y)) }
    mutating func l(_ x: CGFloat, _ y: CGFloat) { addLine(to: CGPoint(x: x, y: y)) }
    mutating func c(_ x1: CGFloat, _ y1: CGFloat, _ x2: CGFloat, _ y2: CGFloat, _ x: CGFloat, _ y: CGFloat) {
        addCurve(to: CGPoint(x: x, y: y), control1: CGPoint(x: x1, y: y1), control2: CGPoint(x: x2, y: y2))
    }
}
