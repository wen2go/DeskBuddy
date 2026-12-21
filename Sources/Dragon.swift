import SwiftUI

extension Color {
    init(rgb: Int) {
        self.init(red: Double(rgb >> 16 & 255) / 255, green: Double(rgb >> 8 & 255) / 255, blue: Double(rgb & 255) / 255)
    }
}

private extension Path {
    init(_ x: Double, _ y: Double, _ draw: (inout Path) -> Void) {
        self.init()
        move(to: .init(x: x, y: y))
        draw(&self)
    }
    mutating func line(_ x: Double, _ y: Double) { addLine(to: .init(x: x, y: y)) }
    mutating func q(_ cx: Double, _ cy: Double, _ x: Double, _ y: Double) {
        addQuadCurve(to: .init(x: x, y: y), control: .init(x: cx, y: cy))
    }
    mutating func c(_ a: Double, _ b: Double, _ c: Double, _ d: Double, _ x: Double, _ y: Double) {
        addCurve(to: .init(x: x, y: y), control1: .init(x: a, y: b), control2: .init(x: c, y: d))
    }
}

struct Dragon: View {
    static let artwork: Image = {
        let url = Bundle.main.url(forResource: "Nailoong", withExtension: "png")
            ?? URL(fileURLWithPath: "Assets/Nailoong.png")
        guard let source = NSImage(contentsOf: url) else { fatalError("缺少角色素材 Nailoong.png") }
        return Image(nsImage: source).renderingMode(.original)
    }()

    let move: Move?
    let time: Double

    var body: some View {
        Canvas { context, size in
            let scale = min(size.width, size.height) / 240
            context.translateBy(x: (size.width - 240 * scale) / 2, y: (size.height - 240 * scale) / 2)
            context.scaleBy(x: scale, y: scale)
            var artist = Artist(g: context, move: move, t: time)
            artist.draw()
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityLabel("奶龙，" + (move?.rawValue ?? "正在陪你办公"))
    }
}

struct LiveDragon: View {
    let session: Session?
    @Environment(\.accessibilityReduceMotion) private var reduce

    var body: some View {
        if reduce {
            Dragon(move: session?.move, time: 1.65)
        } else {
            DragonLoop(session: session)
                .id(session)
                .accessibilityLabel("奶龙，" + (session?.move.rawValue ?? "正在陪你办公"))
        }
    }
}

private struct DragonLoop: NSViewRepresentable {
    let session: Session?
    // The pet and dashboard share just the current clip, not a copy per window or per exercise.
    @MainActor private static var cached: (session: Session?, clips: [CAKeyframeAnimation])?

    @MainActor private func clips() -> [CAKeyframeAnimation] {
        if let cached = Self.cached, cached.session == session { return cached.clips }
        let move = session?.move
        let period: Double
        switch move {
        case nil: period = 4.7
        case .march: period = 2 / 1.4
        case .knees, .leg, .turn, .hip, .back: period = 2 / 0.55
        case .toe, .heel: period = 2
        case .squat: period = 4
        case .ankle: period = 2 * .pi / 0.78
        case .wrist: period = 2 * .pi / 0.7
        case .stand: period = 7
        default: period = 3.6
        }
        func clip(start: Double, duration: Double, repeats: Bool) -> CAKeyframeAnimation {
            let animation = CAKeyframeAnimation(keyPath: "contents")
            animation.beginTime = start
            animation.duration = duration
            animation.calculationMode = .discrete
            if repeats { animation.repeatCount = .infinity }
            let count = move == nil ? 24 : min(48, Int(ceil(duration * 15)))
            let frames = (0..<count).compactMap { i -> CGImage? in
                autoreleasepool {
                    let time = start + Double(i) * duration / Double(count)
                    let pose = Dragon(move: move, time: time).frame(width: 240, height: 240)
                    return ImageRenderer(content: pose).cgImage
                }
            }
            assert(frames.count == count)
            animation.values = frames
            return animation
        }
        // Stand up or lower into the wall sit once, then loop only the held pose.
        let intro = move == .stand ? 1.5 : move == .wall ? 1.8 : 0
        var result: [CAKeyframeAnimation] = []
        if intro > 0 { result.append(clip(start: 0, duration: intro, repeats: false)) }
        result.append(clip(start: intro, duration: period, repeats: true))
        let start = CACurrentMediaTime() - (session.map { Date().timeIntervalSince($0.start) } ?? 0)
        for clip in result { clip.beginTime += start }
        Self.cached = (session, result)
        return result
    }

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        let layer = CALayer()
        layer.contentsGravity = .resizeAspect
        view.layer = layer
        view.wantsLayer = true
        let animations = clips()
        layer.contents = animations.first?.values?.first
        for clip in animations { layer.add(clip, forKey: nil) }
        return view
    }
    func updateNSView(_ view: NSView, context: Context) {}
}

private struct Artist {
    var g: GraphicsContext
    let move: Move?
    let t: Double
    let ink = Color(rgb: 0x3e5254)
    let honey = Color(rgb: 0xffb436)
    let orange = Color(rgb: 0xf48b2b)
    let light = Color(rgb: 0xffed91)

    func wave(_ seconds: Double) -> Double { (1 - cos(t * .pi * 2 / seconds)) / 2 }

    func line(_ p: Path, _ width: Double, _ color: Color) {
        g.stroke(p, with: .color(color), style: .init(lineWidth: width, lineCap: .round, lineJoin: .round))
    }

    func oval(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double, _ color: Color) {
        g.fill(Path(ellipseIn: CGRect(x: x-rx, y: y-ry, width: rx*2, height: ry*2)), with: .color(color))
    }

    func rounded(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ r: Double, _ color: Color) {
        let rect = CGRect(x: x, y: y, width: w, height: h)
        g.fill(Path(roundedRect: rect, cornerRadius: r), with: .color(color))
    }

    func volume(_ p: Path, _ colors: [Color], x: Double, y: Double, radius: Double) {
        g.fill(p, with: .radialGradient(Gradient(colors: colors), center: .init(x: x, y: y),
                                         startRadius: 0, endRadius: radius))
    }

    func paw(x: Double, y: Double, angle: Double, foot: Bool = false, palm: Bool = false) {
        var local = self
        local.g.translateBy(x: x, y: y)
        local.g.rotate(by: .degrees(angle))
        let size = foot ? 17.0 : 13.4
        let pad = Path(ellipseIn: CGRect(x: -size, y: -12.8, width: size*2, height: 25.6))
        local.volume(pad, [Color(rgb: 0xffd056), Color(rgb: 0xffbc43), Color(rgb: 0xffa239)], x: -4, y: -3, radius: 21)
        if palm { local.oval(0, 1, 7.5, 4.4, Color(rgb: 0xff9e7d)) }
        for i in [-1.0, 0.0, 1.0] {
            var nail = local
            let spacing = foot ? 10.0 : 7.4
            nail.g.translateBy(x: i*spacing, y: -10.9+2.3*abs(i))
            nail.g.rotate(by: .degrees(i*19))
            let claw = Path(-3.6, 1.8) {
                $0.q(-4, -2, -0.3, -4.4); $0.q(3.9, -3.5, 3.8, 2)
                $0.q(0, 5, -3.6, 1.8)
            }
            nail.volume(claw, [Color(rgb: 0xbe8851), Color(rgb: 0x91552a), Color(rgb: 0x763718)],
                        x: 1, y: 0, radius: 5.5)
        }
    }

    func limb(_ p: Path, width: Double) {
        let rect = p.boundingRect.insetBy(dx: -width*0.5, dy: -width*0.5)
        let stroke = p.strokedPath(.init(lineWidth: width, lineCap: .round, lineJoin: .round))
        volume(stroke, [light, Color(rgb: 0xffcd51), Color(rgb: 0xffad34), orange],
               x: rect.midX-rect.width*0.22, y: rect.minY-6, radius: max(rect.width, rect.height)*1.13)
    }

    mutating func draw() {
        let step = sin(t * .pi * (move == .march ? 1.4 : 0.55))
        let up = wave(3.6), breath = sin(move == nil ? t * 2 * .pi / 4.7 : t * 2.1)
        let sit: Double
        switch move {
        case .stand: sit = 1 - min(1, t/1.5)
        case .squat: sit = 1 - wave(4)
        case .wall: sit = min(1, t/1.8)
        default: sit = move?.seated == true ? 1 : 0
        }
        let lift = move == .toe ? 10 * wave(2) : 0
        let lean = move == .push ? 19 * up : 0
        let dx = move == .march ? 5*step : move == .wall ? -23*sit : move == .push ? -7 : 0
        let y = 21*sit - lift + (move == .march ? 4*abs(step) : 0)
        oval(116, 222, 73, 7, ink.opacity(0.14))
        oval(117, 222, 49, 4, ink.opacity(0.12))
        if move == .wall || move == .push {
            let x = move == .wall ? 41.0 : 221.0
            rounded(x-6, 52, 12, 173, 6, Color(rgb: 0x649d9f))
            for j in 0..<6 { line(Path(x-2, 64+Double(j)*29) { $0.line(x+2, 69+Double(j)*29) }, 2, .white.opacity(0.65)) }
        } else if sit > 0 || move == .stand || move == .squat {
            for x in [65.0, 162.0] { rounded(x, 199, 13, 25, 5, Color(rgb: 0x356876)) }
            rounded(55, 192, 130, 16, 8, Color(rgb: 0x4ba7a2))
            rounded(59, 193, 122, 5, 2.5, Color(rgb: 0x97e4d1))
        }
        let world = g
        g.translateBy(x: dx, y: y)
        let lower = g
        let inFront = move == .leg || move == .knees || move == .ankle || move == .march || move == .heel || move == .wall
        if !inFront { feet(y: y, step: step, sit: sit) }
        g.translateBy(x: 120, y: 176)
        g.rotate(by: .degrees(lean))
        g.translateBy(x: -120, y: -176)
        let upper = g
        let raised = move == nil || move == .reach || move == .open || move == .shrug || move == .stand
        if raised { arms(up: up, step: step) }
        torso(sit: sit, up: up, breath: breath)
        if inFront {
            g = lower
            feet(y: y, step: step, sit: sit)
            g = upper
        }
        head(breath: breath, up: up, step: step)
        if move == .drink { cup(up: up) }
        else if !raised { arms(up: up, step: step) }
        g = world
        if move == .core || move == .squeeze || move == .shoulder {
            for s in [-1.0, 1.0] {
                let x = 120 + s * (83 - up*14)
                let h = move == .shoulder ? 155.0 : move == .squeeze ? 199 : 176
                let marks = Path(x+s*9, h-7) { $0.line(x, h); $0.line(x+s*9, h+7) }
                line(marks, 6, .white)
                line(marks, 3, Color(rgb: 0x187d72))
            }
        }
    }

    func torso(sit: Double, up: Double, breath: Double) {
        let tuck = move == .core || move == .squeeze ? 6*up : breath
        let low = 204 - 17*sit
        let shape = Path(120, 91) {
            $0.c(87, 91, 70, 102, 71, 135)
            $0.c(74+tuck, 157, 49+tuck, low, 120, low)
            $0.c(179-tuck, low, 169-tuck, 161, 168, 129)
            $0.c(168, 106, 153, 91, 120, 91)
        }
        volume(shape, [light, Color(rgb: 0xffd952), honey, orange], x: 112, y: 150, radius: 61)
        let shadow = Color(rgb: 0xf37312)
        volume(shape, [shadow.opacity(0.84), shadow.opacity(0.65), shadow.opacity(0)],
               x: 120, y: 87, radius: 55)
        let width = 36-tuck
        let belly = Path(ellipseIn: CGRect(x: 127-width, y: 123, width: width*2, height: low-129))
        volume(belly, [Color(rgb: 0xfff4cf), Color(rgb: 0xffe3af), Color(rgb: 0xffcb7e)],
               x: 120, y: 159, radius: 46)
    }

    func feet(y: Double, step: Double, sit: Double) {
        for s in [-1.0, 1.0] {
            let high = max(0, s * step)
            let x = 120 + s*28
            var fx = x + s*(4+sit*6)
            var fy = 211 - y
            var angle = 0.0
            switch move {
            case .march, .knees: fy -= 32*high; fx += 6*high*s
            case .leg: fy -= 32*high; fx += 26*high*s; angle = -44*high*s
            case .ankle:
                let a = -s*t*3, amount = max(0, sin(t*0.78)*s)
                fx += 11*cos(a)*amount; fy += (10*sin(a)-22)*amount; angle = 33*cos(a)*amount
            case .toe, .heel: fy -= 7*wave(2); angle = 30*s*wave(2)
            case .hip: fx += s*high*41; fy -= high*23; angle = -s*high*36
            case .back: fx += high*52; fy -= high*27; angle = high*45
            case .wall: fx += 37*sit
            default: break
            }
            let kneeX = move == .wall ? x + 48*sit : x+s*(6+high*6)
            let kneeY = move == .wall ? 149.0 : fy - 12
            limb(Path(x, 181-sit*9) { $0.q(kneeX, kneeY, fx, fy) }, width: 32)
            paw(x: fx, y: fy, angle: 180+angle, foot: true)
        }
    }

    mutating func head(breath: Double, up: Double, step: Double) {
        let saved = g
        let yaw = move == .turn ? step : move == .push ? 0.82 : move == .back ? -0.72 : move == .chin ? -0.8 : 0
        let rise = move == .shrug ? 6*up : move == .reach ? -5*up : move == .drink ? 0 : 1.5*breath
        let nod = move == .chin ? 12*up : 0
        let tilt = move == .march ? 5*step : move == nil ? 2.8*breath : 0
        g.translateBy(x: 120+13*yaw+nod, y: 67+rise)
        g.rotate(by: .degrees(tilt+yaw*7))
        g.scaleBy(x: 0.477*(1-0.1*abs(yaw)), y: 0.477)
        g.translateBy(x: -278, y: -135)

        // The upper silhouette uses the source alpha. The lower arc separates chin and shoulders.
        let head = Path(164, 15) {
            $0.line(398, 15); $0.line(398, 136); $0.line(388, 150)
            $0.c(390, 205, 347, 245, 276, 245)
            $0.c(213, 245, 170, 214, 170, 147)
            $0.line(164, 15)
        }
        g.clip(to: head)
        let texture = CGRect(x: 0, y: 0, width: 500, height: 500)
        let blink = abs(t.truncatingRemainder(dividingBy: 4.7)-4.5) < 0.10
        let shut = blink || (move == .drink && up > 0.84)
        if shut || move == .turn || yaw != 0 {
            // Moving features use a clean head surface so the original eyes never show through.
            let face = Path(273, 25) {
                $0.c(196, 25, 168, 73, 170, 147)
                $0.c(170, 214, 213, 245, 276, 245)
                $0.c(347, 245, 390, 205, 387, 157)
                $0.c(374, 95, 367, 26, 273, 25)
            }
            volume(face, [Color(rgb: 0xfff396), Color(rgb: 0xffe061), Color(rgb: 0xffd04d),
                          Color(rgb: 0xffbe39), Color(rgb: 0xf9952a)], x: 236, y: 30, radius: 229)
            g.clip(to: face)
            for (x, y) in [(236.0, 117.0), (338.0, 109.0)] {
                let shift = yaw * 21 - abs(yaw)*(x-286)*0.17
                if shut {
                    line(Path(x-16+shift, y) { $0.q(x+shift, y+12, x+16+shift, y-1) }, 5, Color(rgb: 0x753b16))
                } else {
                    var eye = g
                    eye.clip(to: Path(ellipseIn: CGRect(x: x-25+shift, y: y-22, width: 50, height: 44)))
                    eye.draw(Dragon.artwork, in: texture.offsetBy(dx: shift, dy: 0))
                }
            }
            let dx = 27*yaw
            g.clip(to: Path(ellipseIn: CGRect(x: 284+dx, y: 151, width: 26, height: 28)))
            g.draw(Dragon.artwork, in: texture.offsetBy(dx: dx, dy: 0))
        } else {
            g.draw(Dragon.artwork, in: texture)
        }
        g = saved
    }

    func arms(up: Double, step: Double) {
        for s in [-1.0, 1.0] {
            var x = 120+s*36, y = 124.0
            var hx = 120+s*54, hy = 162+sin(t*2)*2
            var ex = 120+s*68, ey = 141.0
            var angle = s*158, palm = false
            switch move {
            case nil:
                let sway = sin(t * 2 * .pi / 4.7 + s*0.4)
                hx = 120+s*(65+3*sway); hy = 92-5*s-3*sway
                ex = 120+s*87; ey = 122-4*s
                angle = -s*(32+sway*6); palm = true
            case .reach:
                hx = 120+s*(53+15*up+15*sin(up * .pi)); hy = 163-125*up
                ex = 120+s*(71+21*up); ey = 143-58*up
                angle = s*(155-175*up); palm = true
            case .stand:
                let stretch = min(1,t/1.5) * (1-wave(7)*0.7)
                hx = 120+s*(53+24*stretch); hy = 160-70*stretch
                ex = 120+s*84; ey = 143-30*stretch
                angle = s*(145-134*stretch); palm = true
            case .shrug:
                y -= up*28; x += s*up*10; ex += s*up*8; ey -= up*32
                hy -= up*31; hx += s*up*10
            case .open:
                hx = 120+s*(45+51*up); hy = 159-42*up
                ey = 164-37*up; ex = 120+s*(67+9*up)
                angle = s*(155-76*up); palm = true
            case .shoulder:
                hx = 120+s*(14+52*up); hy = 150-26*up
                ey = 181-10*up; ex = 120+s*(54+26*up)
                angle = s*(36-52*up)
            case .wrist:
                let swap = tanh(sin(t*0.7)*4)
                hx = 120+swap*42+9*s; hy = 144+8*s
                ey = 168; ex = 120+s*31+swap*35; angle = swap*60
            case .march:
                hx -= s*23 + 30*step; hy -= 11+17*step*s; ey += 22*step*s
                angle = s*185+step*62
            case .core, .squeeze, .wall, .squat:
                hx = 120+s*(19-up*6); hy = move == .squat ? 146 : 158
                ey = 167; angle = -s*92
            case .push:
                let a = up * 19 * Double.pi / 180
                let h = 130+12*s-176
                hx = 120+91*cos(a)+h*sin(a); hy = 176-91*sin(a)+h*cos(a)
                x = 130+s*10; ex = 161-36*up; ey = 159+13*up
                angle = 38-19*up
            case .back:
                hx = 75+s*15; ex = 74+s*30; ey = 162; angle = -110
            default: break
            }
            limb(Path(x, y) { $0.q(ex, ey, hx, hy) }, width: 27)
            paw(x: hx, y: hy, angle: angle, palm: palm)
        }
    }

    func cup(up: Double) {
        let y = 139 - 35*up
        let x = 129.0
        for s in [-1.0, 1.0] {
            limb(Path(120+s*37, 128) { $0.q(120+s*74, 169, x+s*21, y+17) }, width: 25)
        }
        let straw = Path(x+9, y+11) { $0.line(x+9, y-15); $0.line(x, y-22) }
        line(straw, 6, Color(rgb: 0x914b35))
        line(straw, 3.5, Color(rgb: 0xff9579))
        let cup = Path(x-22, y) {
            $0.line(x+22, y); $0.line(x+17, y+34)
            $0.q(x, y+41, x-17, y+34); $0.line(x-22, y)
        }
        volume(cup, [Color(rgb: 0xb7efff), Color(rgb: 0x66c7f4), Color(rgb: 0x367bbf)],
               x: x-10, y: y+9, radius: 34)
        rounded(x-24, y-3, 48, 8, 4, .white)
        oval(x-6, y+12, 3, 3, .white)
        oval(x+4, y+21, 2.5, 2.5, .white)
        for s in [-1.0, 1.0] { paw(x: x+s*23, y: y+17, angle: -s*77) }
    }
}
