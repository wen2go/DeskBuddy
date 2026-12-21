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

private extension PetPose {
    var label: String {
        switch self {
        case .idle: return "正在陪你办公"
        case .yawn: return "打个哈欠，准备活动一下"
        case .celebration: return "打卡成功"
        case .activity(let move, _, _): return move.rawValue
        }
    }

    var period: Double {
        if self == .yawn || self == .celebration { return 3 }
        if case .activity(.pelvic, _, let cycle?) = self { return cycle }
        return move?.period ?? 4.8
    }
}

struct Dragon: View {
    static let artwork: Image = {
        let url = Bundle.main.url(forResource: "Nailoong", withExtension: "png")
            ?? URL(fileURLWithPath: "Assets/Nailoong.png")
        guard let source = NSImage(contentsOf: url) else { fatalError("缺少角色素材 Nailoong.png") }
        return Image(nsImage: source).renderingMode(.original)
    }()

    let pose: PetPose
    let time: Double

    var body: some View {
        Canvas { context, size in
            let scale = min(size.width, size.height) / 240
            context.translateBy(x: (size.width - 240 * scale) / 2, y: (size.height - 240 * scale) / 2)
            context.scaleBy(x: scale, y: scale)
            var artist = Artist(g: context, pose: pose, t: time)
            artist.draw()
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityLabel("奶龙，" + pose.label)
    }
}

struct LiveDragon: View {
    let pose: PetPose
    @Environment(\.accessibilityReduceMotion) private var reduce

    var body: some View {
        if reduce {
            Dragon(pose: pose, time: pose.period * 0.38)
        } else {
            DragonLoop(pose: pose)
                .id(pose)
                .accessibilityLabel("奶龙，" + pose.label)
        }
    }
}

private struct DragonLoop: NSViewRepresentable {
    let pose: PetPose
    // The pet and dashboard share just the current clip, not a copy per window or per exercise.
    @MainActor private static var cached: (pose: PetPose, clips: [CAKeyframeAnimation])?

    @MainActor private func clips() -> [CAKeyframeAnimation] {
        if let cached = Self.cached, cached.pose == pose { return cached.clips }
        let move = pose.move
        func clip(start: Double, duration: Double, repeats: Bool) -> CAKeyframeAnimation {
            let animation = CAKeyframeAnimation(keyPath: "contents")
            animation.beginTime = start
            animation.duration = duration
            animation.calculationMode = .discrete
            if repeats { animation.repeatCount = .infinity }
            let count = pose == .idle ? 24 : min(48, Int(ceil(duration * 15)))
            let frames = (0..<count).compactMap { i -> CGImage? in
                autoreleasepool {
                    let time = start + Double(i) * duration / Double(count)
                    let frame = Dragon(pose: pose, time: time).frame(width: 240, height: 240)
                    return ImageRenderer(content: frame).cgImage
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
        result.append(clip(start: intro, duration: pose.period, repeats: true))
        var start = CACurrentMediaTime()
        if case .activity(_, let date?, let cycle) = pose {
            start -= Date().timeIntervalSince(date)
            if let cycle { result.last?.duration = cycle }
        }
        for clip in result { clip.beginTime += start }
        Self.cached = (pose, result)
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
    let pose: PetPose
    let t: Double
    var move: Move? { pose.move }
    var phase: Double { move == .pelvic ? 0 : (t / pose.period).truncatingRemainder(dividingBy: 1) }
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
        let d = expression
        let bounce = sin(4 * .pi * phase)
        let step = move == .march ? sin(6 * .pi * phase) : sin(t * .pi * 0.55)
        let up = move == .pelvic ? 0 : wave(3.6)
        let sit: Double
        switch move {
        case .stand: sit = 1 - min(1, t/1.5)
        case .squat: sit = 1 - wave(4)
        case .wall: sit = min(1, t/1.8)
        default: sit = pose == .yawn || move?.seated == true ? 1 : 0
        }
        let lift = move == .toe ? 10 * wave(2) : 0
        let lean = move == .push ? 19 * up : 0
        let dx = move == .march ? 2.5*step : move == .wall ? -23*sit : move == .push ? -7 : 0
        let y = 21*sit - lift + (move == .march ? -3*abs(step) : pose == .celebration ? -3*beat*d : 0)
        oval(118, 223, 72, 6, ink.opacity(0.12))
        oval(118, 223, 43, 3, ink.opacity(0.13))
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
        if !inFront { feet(y: pose == .celebration ? 0 : y, step: move == .pelvic ? 0 : step, sit: sit) }
        g.translateBy(x: 120, y: 176)
        g.rotate(by: .degrees(lean))
        g.translateBy(x: -120, y: -176)
        let upper = g
        let raised = move == nil || move == .reach || move == .open || move == .shrug || move == .stand || move == .march
        if raised && pose != .yawn { arms(up: up, step: step) }
        torso(sit: sit, up: up, breath: 1.1*bounce)
        if inFront {
            g = lower
            feet(y: move == .march ? 0 : y, step: step, sit: sit)
            g = upper
        }
        head(up: up, step: step)
        if pose == .yawn {
            hand(-1, x: 70, y: 156-12*d, ex: 47, ey: 136, angle: -175)
            glow(163-23*d, 157-54*d, 21, 23, Color(rgb: 0xc25700).opacity(0.55))
            hand(1, x: 163-23*d, y: 150-54*d, ex: 190-7*d, ey: 153-12*d, angle: -19)
        } else if move == .drink {
            glow(128, 167-34*d, 36, 20, Color(rgb: 0xcb4f07).opacity(0.47))
            cup(up: d*(1-0.023*bounce))
        } else if !raised {
            arms(up: up, step: step)
        }
        switch move {
        case nil, .reach, .drink, .march, .stand: marks(d)
        default: break
        }
        g = world
        if move == .pelvic {
            let stage = PelvicPhase.phases.first { $0.period == pose.period }
            let hold = stage?.hold ?? pose.period / 2
            let lift = smooth(min(t, hold - t) / min(0.1, hold/3))
            let color = Color(rgb: stage?.color ?? 0x13715d)
            glow(120, 197, 37, 23, color.opacity(0.16 + 0.55*lift))
            let h = 205 - 14*lift
            let arrow = Path(107, h) { $0.line(120, h-10*lift); $0.line(133, h) }
            line(arrow, 10, .white)
            line(arrow, 5, color)
        }
        if move == .core || move == .shoulder {
            for s in [-1.0, 1.0] {
                let x = 120 + s * (83 - up*14)
                let h = move == .shoulder ? 155.0 : 176
                let marks = Path(x+s*9, h-7) { $0.line(x, h); $0.line(x+s*9, h+7) }
                line(marks, 6, .white)
                line(marks, 3, Color(rgb: 0x187d72))
            }
        }
    }

    func torso(sit: Double, up: Double, breath: Double) {
        let tuck = move == .core ? 6*up : breath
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

    func head(up: Double, step: Double) {
        var a = self
        let yaw = move == .turn ? step : move == .push ? 0.82 : move == .back ? -0.72 : move == .chin ? -0.8 : 0
        let d = expression
        let cycle = sin(2 * .pi * phase)
        let bounce = sin(4 * .pi * phase)
        var tilt = yaw*7, shift = 13*yaw, rise = 1.5*cycle
        switch pose {
        case .idle:
            tilt = 8*gaze
            shift = 3*gaze
            rise = 1.7*bounce
        case .yawn:
            tilt = 6*d - 4*cycle
            rise = 3*d + 2*cycle
        case .celebration:
            tilt = 11*d + 2*bounce
            rise = 2 - 5*d - 1.2*bounce
        case .activity(let move, _, _):
            switch move {
            case .reach:
                tilt = 3*cycle
                rise = -6*d - 1.2*beat
            case .drink: rise = 1.4*(1-d) + 0.8*d*bounce
            case .march:
                tilt = 5*step - 5*d
                shift = 2.6*step
            case .shrug: rise = 6*up
            case .chin: shift += 12*up
            default: break
            }
        }
        a.g.translateBy(x: 120+shift, y: 67+rise)
        a.g.rotate(by: .degrees(tilt))
        a.g.scaleBy(x: 1-0.1*abs(yaw), y: 1)
        a.face(d, yaw: yaw)
    }

    func arms(up: Double, step: Double) {
        for s in [-1.0, 1.0] {
            var x = 120+s*36, y = 124.0
            var hx = 120+s*54, hy = 162+sin(t*2)*2
            var ex = 120+s*68, ey = 141.0
            var angle = s*158, palm = false
            switch move {
            case nil:
                let bounce = sin(4 * .pi * phase)
                if pose == .celebration {
                    let high = s > 0 ? expression : expression*0.79
                    hand(s, x: 120+s*(54+16*high+6*bounce*expression),
                         y: 161-(s > 0 ? 81 : 62)*high+5*sin(2 * .pi * phase),
                         ex: 120+s*83, ey: 150-18*high, angle: s*(155-178*high-21*bounce), palm: true)
                } else {
                    hand(s, x: 120+s*(63+3*bounce), y: 97-5*s-5*(expression+0.2*bounce),
                         ex: 120+s*87, ey: 120-3*s, angle: -s*(32+6*bounce), palm: true)
                }
                continue
            case .reach:
                let reach = expression*0.76 + wave(pose.period)*0.24
                hand(s, x: 120+s*(56+9*reach+11*sin(reach * .pi)), y: 160-131*reach-3*beat*expression,
                     ex: 120+s*(73+9*reach), ey: 148-61*reach, angle: s*(160-176*reach), palm: true)
                continue
            case .march, .stand:
                let power: Double
                if move == .stand {
                    power = s < 0 ? min(1, t/1.5)*(0.65+0.32*expression) : 0.10+0.07*beat
                } else {
                    power = s < 0 ? 0.25+0.66*expression+0.13*step : 0.08-0.24*step
                }
                hand(s, x: 120+s*(49+16*power), y: 152-106*power, ex: 120+s*(78+7*power),
                     ey: 145-29*power, angle: 0, fist: true)
                continue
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
            case .core, .wall, .squat, .pelvic:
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
            limb(Path(120+s*34, 124) { $0.q(120+s*47, 163, x+s*21, y+17) }, width: 25)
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

private extension Artist {
    enum Mood { case peek, sleepy, happy, sip, effort, wink }

    var mood: Mood {
        switch pose {
        case .idle: return .peek
        case .yawn: return .sleepy
        case .celebration: return .wink
        case .activity(let move, _, _):
            switch move {
            case .drink: return .sip
            case .reach, .open, .shrug, .shoulder, .wrist: return .happy
            case .march, .stand, .wall, .squat, .core, .push, .knees, .hip: return .effort
            default: return .peek
            }
        }
    }

    var chocolate: Color { Color(rgb: 0x522408) }
    func smooth(_ v: Double) -> Double {
        let x = max(0, min(1, v))
        return x * x * (3 - 2 * x)
    }
    func pulse(_ center: Double, _ half: Double) -> Double {
        smooth(1 - abs(phase - center) / half)
    }
    var expression: Double {
        let strength: Double
        switch mood {
        case .peek: strength = 0.35
        case .sleepy: strength = 0.84
        case .happy: strength = 0.85
        case .sip: strength = 0.69
        case .effort: strength = 0.65
        case .wink: strength = 0.60
        }
        return smooth((0.5 - 0.5 * cos(2 * Double.pi * phase)) / strength)
    }
    var wink: Double { smooth((expression - 0.77) / 0.23) * (1 - pulse(0.575, 0.135)) }
    var gaze: Double {
        0.78 * (smooth((phase - 0.09) / 0.06) - smooth((phase - 0.42) / 0.06))
            - 0.92 * (smooth((phase - 0.42) / 0.06) - smooth((phase - 0.80) / 0.06))
    }
    var beat: Double { 0.5 - 0.5 * cos(phase * Double.pi * 4) }
    func glow(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ color: Color) {
        var c = g
        c.translateBy(x: x, y: y)
        c.scaleBy(x: w, y: h)
        c.fill(
            Path(ellipseIn: CGRect(x: -1, y: -1, width: 2, height: 2)),
            with: .radialGradient(
                Gradient(colors: [color, color.opacity(0.48), color.opacity(0)]), center: .zero, startRadius: 0,
                endRadius: 1))
    }
    func ball(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ colors: [Int]) {
        let shape = Path(ellipseIn: CGRect(x: x - w, y: y - h, width: 2 * w, height: 2 * h))
        volume(shape, colors.map { Color(rgb: $0) }, x: x - 0.32 * w, y: y - 0.65 * h, radius: 1.75 * max(w, h))
    }
    func stroke(_ p: Path, _ w: Double) {
        var a = self
        a.g.translateBy(x: 0, y: 1.25)
        a.line(p, w + 1, Color(rgb: 0xfff28c).opacity(0.72))
        line(p, w + 0.7, Color(rgb: 0xcd6e11).opacity(0.48))
        line(p, w, chocolate)
    }

    func eye(side s: Double, degree d: Double) {
        var a = self
        let bias = mood == .peek ? gaze : 0.0
        let winkEye = mood == .wink && s > 0
        var close = pulse(0.91, 0.034)
        if mood == .sleepy { close = 0.35 + 0.65 * smooth(d * 1.20) }
        if mood == .happy { close = max(close, smooth(d * 1.35)) }
        if mood == .sip { close = max(close, smooth((d - 0.40) * 1.9)) }
        if winkEye { close = max(close, wink) }
        let scrunch = (mood == .happy || winkEye)
        let x = s * (22.8 - (mood == .effort ? d : 0)) + 1.8 + bias * 1.2
        let y = -9.0 - s * 0.6 + (mood == .sleepy ? 1.5 * d : 0)
        a.g.translateBy(x: x, y: y)
        a.g.rotate(by: .degrees(5 * s))
        if close < 0.86 {
            let rx = 11.0 + (mood == .wink ? 0.9 * d : 0)
            let ry = 10.8 + (mood == .peek ? 0.8 * beat : 0)
            let gazeX = mood == .peek ? 3.0 * bias : mood == .effort ? -1.7 * d : 0
            let gazeY = mood == .sip ? 2.3 * d : mood == .peek ? -1 : mood == .sleepy ? 1.3 : 0.05
            let top = -ry + 1.76 * ry * close - (mood == .effort ? 2 * d : 0)
            var c = a
            if close > 0.001 {
                c.g.clip(
                    to: Path(-16, top) { p in
                        p.q(0, top + (scrunch ? -8 : 2.0) * close, 16, top)
                        p.line(16, 16)
                        p.line(-16, 16)
                        p.closeSubpath()
                    })
            }
            if mood == .effort {
                c.g.clip(
                    to: Path(-17, -10 + s * 9 * d) { p in
                        p.line(17, -10 - s * 9 * d)
                        p.line(17, 16)
                        p.line(-17, 16)
                        p.closeSubpath()
                    })
            }
            c.glow(-0.6, -0.6, rx + 4, ry + 4, Color(rgb: 0xb85400).opacity(0.85))
            c.ball(0, 0, rx + 0.7, ry + 0.7, [0xb85907, 0xdb850d, 0xffed7b])
            c.ball(0, 0, rx, ry, [0xbdb2a8, 0xfffdfa, 0xfffdfa, 0xe5d1af])
            c.g.clip(to: Path(ellipseIn: CGRect(x: -rx, y: -ry, width: 2 * rx, height: 2 * ry)))
            let px = gazeX + 0.45 - 1.6 * s
            let py = gazeY + 0.35
            let r = 9.25
            let iris = Path(ellipseIn: CGRect(x: px - r, y: py - r, width: 2 * r, height: 2 * r))
            c.g.fill(
                iris,
                with: .linearGradient(
                    Gradient(colors: [Color(rgb: 0x101608), Color(rgb: 0x276005), Color(rgb: 0x9bda20)]),
                    startPoint: CGPoint(x: px, y: py - 8.8), endPoint: CGPoint(x: px, y: py + 8.8)))
            c.line(iris, 1.1, Color(rgb: 0x253707))
            for i in 0..<28 {
                let f = Double(i) * Double.pi / 14
                let r0 = i % 2 == 0 ? 7.1 : 7.5
                c.line(
                    Path(px + r0 * sin(f), py + r0 * cos(f)) { $0.line(px + 8.5 * sin(f), py + 8.5 * cos(f)) }, 0.42,
                    Color(rgb: 0xe6ff66).opacity(f < 1 || f > 5 ? 0.6 : 0.2))
            }
            c.ball(px, py - 0.4, 6.9, 7.2, [0x293023, 0x0a0904, 0x030701])
            c.oval(px + 2.25, py - 3.4, 1.86, 1.97, .white)
            c.oval(px - 3.0, py + 3.6, 0.8, 0.85, .white.opacity(0.85))
            if close > 0.18 {
                a.line(Path(-9, top + 0.9) { $0.q(0, top + close, 9, top + 0.9) }, 1.65, chocolate.opacity(0.85))
            }
        } else if winkEye {
            a.stroke(
                Path(9, -6) {
                    $0.q(-1, -3, -8, 2)
                    $0.q(0, 2, 9, 5)
                }, 3.0)
        } else if scrunch {
            a.stroke(Path(-9, 3) { $0.c(-6, -6, 4, -9, 9, 2) }, 3.3)
        } else {
            a.stroke(Path(-9, 0) { $0.c(-5, 6, 4, 6, 9, 0) }, 3.0)
        }
        var brow: Path?
        switch mood {
        case .peek:
            if s * bias > 0.02 { brow = Path(-5, -15 - 2 * abs(bias)) { $0.q(1, -19 - 2 * abs(bias), 6, -16) } }
        case .sleepy: brow = Path(-5 * s, -15 + 2 * d) { $0.q(0, -12 + 2 * d, 6 * s, -11 + 2 * d) }
        case .happy: brow = Path(-4, -13) { $0.q(1, -17, 6, -13) }
        case .sip: if d > 0.6 { brow = Path(-4, -13) { $0.q(1, -16, 5, -13) } }
        case .effort: brow = Path(-10 * s, -9 + 3 * d) { $0.q(0, -11, 11 * s, -13 - 5 * d) }
        case .wink: if winkEye { brow = Path(-4, -12) { $0.q(0, -17, 6, -14) } }
        }
        if let brow {
            a.line(
                brow, mood == .effort ? 3.3 : 2.3,
                Color(rgb: mood == .effort ? 0x71300a : 0xa9580a).opacity(mood == .effort ? 0.96 : max(0.05, 0.8 * d))
            )
        }
    }
    func smile(_ width: Double, _ h: Double, _ lip: Double, teeth: Bool = false) {
        let w = width / 2
        let shape = Path(-w, 0) { p in
            p.c(-w - 1.1, -2.2, -w * 0.54, lip, w * 0.05, lip)
            p.c(w * 0.56, lip, w + 1, -2.0, w, 0)
            p.c(0.85 * w, h * 0.72, 0.55 * w, h, 0, h)
            p.c(-0.55 * w, h, -0.85 * w, h * 0.68, -w, 0)
        }
        var a = self
        a.g.translateBy(x: 0, y: 1.5)
        a.line(shape, 1.9, Color(rgb: 0xffed70))
        volume(shape, [Color(rgb: 0x350d0a), Color(rgb: 0x671412), Color(rgb: 0xaa3630)], x: 0, y: 0, radius: h + 2)
        a = self
        a.g.clip(to: shape)
        if teeth {
            a.ball(0, 0, w * 1.52, h * 0.85, [0xf5c8a0, 0xfff8dd, 0xffffff])
        } else {
            a.ball(0.12 * w, h + 0.75, w * 0.91, h * 0.53, [0xff9191, 0xff595e, 0xdc3034])
            a.oval(-0.20 * w, h * 0.68, 1.45, 0.68, Color(rgb: 0xffb19d).opacity(0.9))
        }
        line(shape, 1.75, chocolate)
    }
    func mouth(_ d: Double) {
        var a = self
        let mx = 2.8 + (mood == .peek ? gaze * 2.5 : 0)
        a.g.translateBy(x: mx, y: 9.5)
        switch mood {
        case .peek:
            a.stroke(Path(-7, 0) { $0.c(-4, 2.6 + 2 * d, 4, 3.8 + d, 8, -2.1 * d) }, 2.5)
        case .sleepy:
            let w = 4.0 + 4.3 * d
            let h = 3.1 + d * 9.6
            let p = Path(ellipseIn: CGRect(x: -w, y: 3 - h, width: w * 2, height: h * 2))
            a.volume(p, [Color(rgb: 0x260e03), Color(rgb: 0x691f17)], x: -2, y: -4, radius: h + 6)
            a.g.clip(to: p)
            a.ball(0, 4 + h, w * 1.12, h * 0.7, [0xff8a70, 0xe44543])
            a.line(p, 2.6, chocolate)
        case .happy: a.smile(13 + 13 * d, 6 + 13 * d, 1.7 + 0.7 * d)
        case .sip:
            a.g.translateBy(x: 5.6, y: 4)
            if d < 0.78 {
                a.ball(0, 0, 3.2, 3.7, [0x471500, 0x823311])
            } else {
                a.stroke(
                    Path(-4.6, 0) {
                        $0.q(-2.6, 3.0, 0, 0)
                        $0.q(2.6, 3, 4.6, 0)
                    }, 2.1)
            }
        case .effort:
            a.g.rotate(by: .degrees(-6))
            a.smile(15 + 10 * d, 6 + 6 * d, 2, teeth: true)
        case .wink:
            a.g.rotate(by: .degrees(-6))
            a.smile(14 + 8 * d, 7 + 8 * d, 2.0)
        }
    }
    func face(_ d: Double, yaw: Double) {
        var a = self
        let widen = mood == .sip ? 3.2 * d * (0.4 + 0.38 * sin(phase * Double.pi * 8) + 0.25 * beat) : 0
        let head = Path(-1, -53) { p in
            p.c(-39, -53, -54, -30, -52.5, 6)
            p.c(-52.5 - widen, 38, -29, 53, -0.3, 53)
            p.c(32, 53, 54 + widen, 35, 52.5, 6.5)
            p.c(50.5, -29, 36, -52.8, -1, -53)
        }
        a.glow(0, 42, 51, 20, Color(rgb: 0xc94c04).opacity(0.54))
        a.volume(
            head,
            [
                Color(rgb: 0xfff6a1), Color(rgb: 0xffe75b), Color(rgb: 0xffd347), Color(rgb: 0xffc335),
                Color(rgb: 0xffac2c), Color(rgb: 0xf28118),
            ], x: -15, y: -45, radius: 108)
        a.g.clip(to: head)
        a.glow(-38, -23, 24, 46, Color(rgb: 0xfff6b5).opacity(0.46))
        a.glow(0, 8, 51, 50, Color(rgb: 0xffdf62).opacity(0.88))
        a.glow(1, -55, 39, 7, Color(rgb: 0xfffbc6).opacity(0.72))
        a.glow(-38, -30, 7, 10, Color(rgb: 0xfffada).opacity(0.23))
        a.glow(-32, -37, 10, 7, Color(rgb: 0xfffada).opacity(0.26))
        a.glow(7, 42, 35, 12, Color(rgb: 0xffe66a).opacity(0.3))
        a.glow(-30, 31, 31, 20, Color(rgb: 0xffda50).opacity(0.46))
        a.g.translateBy(x: 11 * yaw, y: 0)
        a.g.scaleBy(x: 1 - 0.17 * abs(yaw), y: 1)
        for s in [-1.0, 1.0] {
            let x = 1.4 + s * (32.5 + 0.5 * widen)
            let y = 6.8 - s * 0.6 + (mood == .sleepy ? 3 : 0)
            let r = 12 + 2.7 * d
            a.glow(x, y, r, 8, Color(rgb: 0xff632d).opacity(mood == .effort ? 0.47 : 0.68))
            a.oval(x, y + 0.4, 6 + d * 0.45, 2.95, Color(rgb: 0xff7946).opacity(0.42))
            a.oval(x - 2.25, y - 0.76, 1.6, 0.8, Color(rgb: 0xffefc3).opacity(0.75))
            a.eye(side: s, degree: d)
        }
        a.mouth(d)
    }
    func sparkle(_ x: Double, _ y: Double, _ radius: Double, _ fill: Int) {
        var a = self
        a.g.translateBy(x: x, y: y)
        a.g.scaleBy(x: radius, y: radius)
        let p = Path(0, -1) { p in
            p.c(0.1, -1, 0.12, -0.34, 0.33, -0.19)
            p.c(0.62, -0.01, 0.8, -0.1, 0.8, 0)
            p.c(0.8, 0.16, 0.16, 0.02, 0.08, 0.83)
            p.q(0, 1.18, -0.08, 0.83)
            p.c(-0.18, 0.04, -0.8, 0.16, -0.8, 0)
            p.c(-0.8, -0.12, -0.2, 0.02, -0.06, -0.9)
            p.q(-0.04, -1, 0, -1)
        }
        a.line(p, 0.23, .white)
        a.g.fill(p, with: .color(Color(rgb: fill)))
    }
    func heart(_ x: Double, _ y: Double, _ r: Double, _ angle: Double) {
        var a = self
        a.g.translateBy(x: x, y: y)
        a.g.rotate(by: .degrees(angle))
        a.g.scaleBy(x: r, y: r)
        let p = Path(0, 0.97) { p in
            p.c(-0.15, 0.91, -1, 0.17, -1, -0.32)
            p.c(-1, -0.94, -0.31, -1.13, 0, -0.59)
            p.c(0.34, -1.13, 1, -0.95, 1, -0.32)
            p.c(1, 0.13, 0.17, 0.87, 0, 0.97)
        }
        a.line(p, 0.22, .white)
        a.volume(
            p, [Color(rgb: 0xff98a3), Color(rgb: 0xff536d), Color(rgb: 0xe83253)], x: -0.55, y: -0.66, radius: 1.44)
        a.oval(-0.52, -0.54, 0.20, 0.12, .white.opacity(0.90))
    }
    func marks(_ d: Double) {
        var a = self
        switch mood {
        case .peek:
            let dir = gaze < 0 ? -1.0 : 1
            a.g.opacity = abs(gaze)
            a.sparkle(120 + dir * 68, 38, 9, 0xf7ae18)
            a.sparkle(120 + dir * 80, 52, 5, 0xffc742)
        case .sleepy:
            for i in 0..<3 {
                let u = (phase * 2 + Double(i) / 3).truncatingRemainder(dividingBy: 1)
                var z = self
                z.g.opacity = sin(u * Double.pi) * d
                z.g.translateBy(x: 173 + u * 25, y: 59 - u * 48)
                z.g.rotate(by: .degrees(10 - 26 * u))
                let s = 3.3 + 3 * u
                let zig = Path(-s, -s) {
                    $0.line(s, -s)
                    $0.line(-s, s)
                    $0.line(s, s)
                }
                z.line(zig, 4.8, .white)
                z.line(zig, 2.8, Color(rgb: 0x7962ae))
            }
        case .happy:
            a.g.opacity = smooth((d - 0.60) * 2.5)
            a.sparkle(47, 85 + beat * 5, 8.4 + 1.9 * beat, 0xffae17)
            a.sparkle(188, 103 + beat * 3, 10 - 2 * beat, 0xffb01c)
            a.sparkle(199, 93 - 4 * beat, 4.2, 0xffb328)
        case .sip:
            for i in 0..<3 {
                let u = (2 * phase + Double(i) * 0.33).truncatingRemainder(dividingBy: 1)
                var b = self
                b.g.opacity = sin(u * Double.pi) * d
                let x = 187 + 6 * sin(u * 2 * Double.pi)
                let y = 106 - 80 * u
                let r = 4 + u * 3.2
                b.ball(x, y, r, r, [0xffffff, 0x9aeaff, 0x47b8e5])
                b.oval(x - 1.6, y - 2, 1.7, 1.5, .white)
            }
        case .effort:
            let drops = Path(170, 33) { p in
                p.c(171, 33, 180, 46, 178, 51)
                p.c(175, 61, 160, 56, 163, 47)
                p.c(164, 43, 169, 33, 170, 33)
            }
            a.g.opacity = d
            a.g.translateBy(x: 0, y: 7 * beat)
            a.line(drops, 2.4, .white)
            a.volume(drops, [.white, Color(rgb: 0x8ce7ff), Color(rgb: 0x37a0df)], x: 167, y: 39, radius: 16)
            a.oval(167, 47, 1.5, 2.8, .white.opacity(0.87))
        case .wink:
            a.g.opacity = d
            a.heart(184, 32 - 6 * beat, 10 + beat * 2, 14)
            a.heart(198, 53 - 5 * beat, 6.6 - beat * 0.4, 24)
            a.sparkle(52, 55 + beat * 4, 7 + 2 * beat, 0xffac13)
        }
    }
    func hand(
        _ s: Double, x: Double, y: Double, ex: Double, ey: Double, angle: Double, palm: Bool = false,
        fist: Bool = false
    ) {
        let h = Path(120 + s * 36, 125) { $0.q(ex, ey, x, y) }
        limb(h, width: 27)
        if fist {
            ball(x, y, 15, 15, [0xffee89, 0xffc742, 0xfc941e])
            for j in -1...1 {
                let k = Double(j)
                let u = x + 6 * k
                let v = y - 8 + abs(k) * 2
                ball(u, v, 5, 5, [0xffea71, 0xffc638, 0xf9a427])
                ball(u, v - 2.3, 2.35, 2, [0xca8242, 0x833e14])
            }
            ball(x - s * 8, y, 6, 6, [0xffe775, 0xffbc3b, 0xff9b21])
        } else {
            paw(x: x, y: y, angle: angle, palm: palm)
        }
    }

}
