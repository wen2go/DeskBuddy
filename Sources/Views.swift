import SwiftUI

private let forest = Color(rgb: 0x124b43)
private let green = Color(rgb: 0x13715d)
private let cream = Color(rgb: 0xf6f8f5)
private let slate = Color(rgb: 0x516863)

private extension Kind {
    var ink: Color {
        switch self {
        case .exercise: return green
        case .water: return Color(rgb: 0x2166aa)
        case .stand: return Color(rgb: 0x985019)
        }
    }
    var tint: Color {
        switch self {
        case .exercise: return Color(rgb: 0xd9f5e7)
        case .water: return Color(rgb: 0xe1f1ff)
        case .stand: return Color(rgb: 0xffecd6)
        }
    }
    var badge: some View {
        Image(systemName: symbol).font(.system(size: 19, weight: .semibold))
            .foregroundStyle(ink).frame(width: 40, height: 40)
            .background(tint, in: RoundedRectangle(cornerRadius: 13))
    }
}

private func clock(_ seconds: Int) -> String {
    String(format: "%02d:%02d", seconds / 60, seconds % 60)
}

private struct Daylight: View {
    var body: some View {
        Canvas { g, size in
            let w = size.width, h = size.height
            func dot(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat, _ color: Color) {
                g.fill(Path(ellipseIn: CGRect(x: x-rx, y: y-ry, width: rx*2, height: ry*2)), with: .color(color))
            }
            dot(w-42, 36, 22, 22, Color(rgb: 0xffdc88))
            for (x, y) in [(w-58, 52.0), (w-190, 35.0)] {
                dot(x, y-3, 14, 12, .white.opacity(0.85))
                dot(x-12, y, 12, 8, .white.opacity(0.85))
                dot(x+12, y, 15, 8, .white.opacity(0.85))
            }
            for i in 0..<3 {
                let height = h - CGFloat(45 - i*18)
                var hill = Path()
                hill.move(to: .init(x: 0, y: h))
                hill.addLine(to: .init(x: 0, y: height + 25))
                hill.addCurve(to: .init(x: w, y: height-18),
                              control1: .init(x: w*0.45, y: height + CGFloat(i*15)),
                              control2: .init(x: w*0.7, y: height - CGFloat((2-i)*46)))
                hill.addLine(to: .init(x: w, y: h))
                hill.closeSubpath()
                g.fill(hill, with: .color(Color(rgb: [0xc3edcf, 0xa2e1be, 0x84d4ad][i])))
            }
            for (x, y) in [(w-183, h-24), (w-32, h-16), (w-15, h-40), (w-204, h-10)] {
                for i in 0..<5 {
                    let a = CGFloat(i) * 2 * .pi / 5
                    dot(x+3*cos(a), y+3*sin(a), 2.5, 2.5, .white)
                }
                dot(x, y, 2.3, 2.3, Color(rgb: 0xffb344))
            }
        }
        .background(LinearGradient(colors: [Color(rgb: 0xcbf0ec), Color(rgb: 0xf3f9dc)], startPoint: .top, endPoint: .bottom))
        .accessibilityHidden(true)
    }
}

private extension Activity {
    var length: String {
        (pelvicTraining ? "\(PelvicPhase.total) 次 · " : "") + "\(duration) 秒"
    }

    var summary: String {
        let style = kind == .exercise ? (animation.seated ? "坐姿" : "站姿") : kind.rawValue
        return style + " · " + length
    }
}

private struct Meadow: View {
    @ObservedObject var model: Reminders
    var snapshotTime: Double?

    private var caption: String {
        if let s = model.active ?? model.preparing { return s.activity.name }
        if model.paused { return "会议模式  ·  剩余时间" }
        if model.offHours { return "奶龙下班了" }
        return model.next.flatMap(model.planned).map { "下次提醒  ·  " + $0.name } ?? "提醒已关闭"
    }
    private var headline: String {
        if let s = model.active ?? model.preparing {
            if model.now < s.start { return s.practice(at: model.now).counter }
            return clock(s.left(model.now))
        }
        if model.paused, let end = model.prefs.pauseUntil { return clock(Int(ceil(end.timeIntervalSince(model.now)))) }
        if let date = model.nextDate { return clock(max(0, Int(ceil(date.timeIntervalSince(model.now))))) }
        return "休息中"
    }
    private var detail: String {
        if let s = model.active ?? model.preparing {
            let guide = s.practice(at: model.now)
            return guide.index < 0 ? "准备跟练" : guide.cue + "  ·  " + guide.counter
        }
        if model.paused { return "暂停提醒，安心开会" }
        if model.offHours { return "工作日 09:00 再见" }
        guard let activity = model.next.flatMap(model.planned) else { return "随时可以手动跟练" }
        return activity.summary
    }

    var body: some View {
        let session = model.active ?? model.preparing
        let showTrack = session?.activity.pelvicTraining == true && session?.left(model.now) != 0
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 5) {
                Label(caption, systemImage: model.quiet ? "moon.zzz.fill" : "bell.fill")
                    .font(.system(size: 13, weight: .semibold))
                Text(headline).font(.system(size: 44, weight: .bold, design: .rounded)).monospacedDigit()
                Text(detail).font(.system(size: 13, weight: .medium)).lineLimit(1).minimumScaleFactor(0.8)
            }
            .foregroundStyle(forest).padding(.leading, 23)
            Spacer(minLength: 0)
            if showTrack, let session {
                BeatLane(session: session, now: model.now)
            }
            Group {
                if let snapshotTime { Dragon(pose: model.pose, time: snapshotTime) }
                else { LiveDragon(pose: model.pose) }
            }.frame(width: showTrack ? 123 : 156, height: 156).padding(.trailing, showTrack ? 8 : 28)
        }
        .frame(height: 164)
        .background(Daylight())
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}

private struct Pill: ButtonStyle {
    var primary = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(primary ? .white : forest)
            .padding(.horizontal, 13).frame(minHeight: 32)
            .background(primary ? green : Color(rgb: 0xe8f2ee), in: Capsule())
            .opacity(configuration.isPressed ? 0.72 : 1)
    }
}

struct Dashboard: View {
    @ObservedObject var model: Reminders
    var snapshotTime: Double? = nil
    @State private var library = false
    private let choices = [1, 5, 10, 15, 20, 25, 30, 40, 45, 50, 60, 75, 90, 120, 150, 180]

    var body: some View {
        VStack(spacing: 14) {
            Meadow(model: model, snapshotTime: snapshotTime)
            HStack(spacing: 21) {
                ForEach([false, true], id: \.self) { tab in
                    Button {
                        library = tab
                    } label: {
                        Text(tab ? "动作库" : "提醒计划")
                            .font(.system(size: 16, weight: library == tab ? .bold : .medium))
                            .foregroundStyle(library == tab ? forest : slate)
                            .frame(height: 35)
                            .overlay(alignment: .bottom) {
                                if library == tab { Capsule().fill(green).frame(height: 3) }
                            }
                    }.buttonStyle(.plain).accessibilityAddTraits(library == tab ? .isSelected : [])
                }
                Spacer()
                Button { model.togglePause() } label: {
                    Label(model.paused ? "恢复提醒" : "暂停 1 小时",
                          systemImage: model.paused ? "bell.fill" : "moon.zzz.fill")
                }.buttonStyle(Pill(primary: model.paused))
            }
            Group {
                if library { Catalogue(model: model) } else { schedule }
            }.frame(height: 336, alignment: .top)
            HStack(spacing: 6) {
                Image(systemName: "pawprint.fill").foregroundStyle(green)
                Text("拖动奶龙换位置，单击打开面板")
                Spacer()
                Button("退出搭子") { NSApp.terminate(nil) }.buttonStyle(.plain)
            }.foregroundStyle(slate).font(.system(size: 12))
        }
        .padding(.horizontal, 20).padding(.vertical, 16)
        .frame(width: 456)
        .background(cream)
        .tint(green)
        .environment(\.colorScheme, .light)
    }

    private var schedule: some View {
        let slots = model.slots
        return VStack(spacing: 10) {
            HStack {
                if let plan = model.prefs.plan {
                    Text("已选 \(plan.count) 个动作").foregroundStyle(slate)
                    if plan.isEmpty {
                        Button("恢复轮换") { model.restoreRotation() }.buttonStyle(.plain).foregroundStyle(green)
                    }
                } else {
                    Text("按顺序轮换 · \(model.exercises.count) 个动作").foregroundStyle(slate)
                }
                Spacer()
                Button { library = true } label: {
                    Label("从动作库添加", systemImage: "plus")
                }.buttonStyle(Pill(primary: true))
            }.font(.system(size: 13, weight: .medium))
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(slots, id: \.self) { slot in
                        if slot != slots.first { Divider().padding(.leading, 50) }
                        row(slot)
                    }
                }.padding(.horizontal, 11)
            }
            .frame(height: 206)
            .background(.white, in: RoundedRectangle(cornerRadius: 18))
            .clipShape(RoundedRectangle(cornerRadius: 18))
            VStack(spacing: 7) {
                HStack {
                    Text("仅工作日 09:00–18:00 提醒")
                    Spacer()
                    Toggle("仅工作日提醒", isOn: Binding(get: { model.prefs.workOnly }, set: model.workOnly)).labelsHidden()
                }
                HStack(spacing: 12) {
                    Text("待机奶龙")
                    Slider(value: Binding(get: { Double(model.idlePercent) }, set: { model.setIdlePercent(Int($0)) }),
                           in: 25...100, step: 5) { Text("待机奶龙大小") }
                        .labelsHidden().disabled(model.prefs.hideIdle)
                    Text(model.prefs.hideIdle ? "隐藏" : "\(model.idlePercent)%").monospacedDigit().frame(width: 43)
                    Toggle("待机时显示奶龙", isOn: Binding(get: { !model.prefs.hideIdle }, set: { model.hideIdle(!$0) }))
                        .labelsHidden()
                }.help("提醒时恢复原大，关闭开关可在待机时完全隐藏奶龙")
            }
            .toggleStyle(.switch).controlSize(.small).font(.system(size: 13, weight: .medium))
            .foregroundStyle(forest).padding(.horizontal, 14).frame(height: 76)
            .background(.white, in: RoundedRectangle(cornerRadius: 18))
        }
    }
    private func row(_ slot: Slot) -> some View {
        let kind = slot.kind
        let activity = model.planned(slot)
        let name = kind == .exercise ? (activity?.name ?? "未选择动作") : kind.rawValue
        let count = slot == .exercise || kind != .exercise ? model.prefs.completed[kind, default: 0] : model.prefs.counts?[activity?.id ?? ""] ?? 0
        return HStack(spacing: 8) {
            if let activity, kind == .exercise {
                Dragon(pose: .activity(activity.animation), time: 1.4).frame(width: 42, height: 42)
            } else { kind.badge }
            VStack(alignment: .leading, spacing: 4) {
                Text(name).font(.system(size: 15, weight: .semibold)).foregroundStyle(forest)
                    .lineLimit(1).minimumScaleFactor(0.75)
                if let activity, kind == .exercise {
                    Text(activity.summary).font(.system(size: 12)).foregroundStyle(slate)
                }
                Text(slot == .exercise ? "今日运动共 \(count) 次" : "今日完成 \(count) 次")
                    .font(.system(size: 11)).foregroundStyle(slate)
            }.frame(maxWidth: .infinity, alignment: .leading)
            Menu {
                ForEach(choices, id: \.self) { value in
                    Button {
                        model.set(slot, minutes: value)
                    } label: {
                        if model.minutes(slot) == value { Label("\(value) 分钟", systemImage: "checkmark") }
                        else { Text("\(value) 分钟") }
                    }
                }
            } label: {
                HStack(spacing: 4) {
                    Text("\(model.minutes(slot)) 分钟").monospacedDigit()
                    Image(systemName: "chevron.down").font(.system(size: 10, weight: .bold))
                }.frame(width: 86, height: 31).background(cream, in: RoundedRectangle(cornerRadius: 9))
            }.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
                .foregroundStyle(forest).accessibilityLabel(name + "提醒间隔")
            Button {
                if let activity { model.start(activity, preparingAt: Date()) }
            } label: {
                Image(systemName: "play.fill").font(.system(size: 12, weight: .bold))
                    .foregroundStyle(kind.ink).frame(width: 32, height: 32).background(kind.tint, in: Circle())
            }.buttonStyle(.plain).help("立即开始" + name).accessibilityLabel("立即开始" + name)
            Toggle(name, isOn: Binding(get: { model.enabled(slot) }, set: { model.set(slot, enabled: $0) }))
                .labelsHidden().toggleStyle(.switch).controlSize(.small)
            if case let .action(item) = slot {
                Button { model.removeFromPlan(item) } label: {
                    Image(systemName: "minus.circle").font(.system(size: 16)).frame(width: 24, height: 32)
                }.buttonStyle(.plain).foregroundStyle(slate)
                    .help("移出计划，保留在动作库").accessibilityLabel("从计划移除" + name)
            }
        }.frame(height: 68).disabled(activity == nil)
    }
}

private struct Catalogue: View {
    @ObservedObject var model: Reminders
    @State private var seated = true
    @State private var adding = false
    @State private var deleting: Activity?

    var body: some View {
        let items = model.catalogue.filter { $0.animation.seated == seated }
        VStack(spacing: 9) {
            HStack(spacing: 10) {
                Picker("动作类型", selection: $seated) {
                    Text("坐姿练习").tag(true)
                    Text("站姿练习").tag(false)
                }.pickerStyle(.segmented).labelsHidden()
                Spacer(minLength: 0)
                if !model.removed.isEmpty {
                    Menu("恢复") {
                        ForEach(model.removed) { activity in
                            Button(activity.name) {
                                seated = activity.animation.seated
                                model.restoreExercise(activity)
                            }
                        }
                    }.menuStyle(.borderlessButton).fixedSize().foregroundStyle(green)
                }
                Button { adding = true } label: {
                    Label("自建动作", systemImage: "square.and.pencil")
                }.buttonStyle(Pill(primary: true))
            }
            HStack {
                Text(model.prefs.plan == nil ? "加入第一个动作后，将只提醒选中的动作" : "已选 \(model.prefs.plan?.count ?? 0) 个动作 · 点「已加入」可移出计划")
                Spacer()
            }.font(.system(size: 12)).foregroundStyle(slate)
            if items.isEmpty {
                Spacer()
                Text("还没有\(seated ? "坐姿" : "站姿")动作，点「自建动作」开始").foregroundStyle(slate)
                Spacer()
            } else {
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(items) { item in exerciseRow(item) }
                    }
                }.id(items.first?.id)
            }
        }
        .sheet(isPresented: $adding) {
            AddExercise(model: model, animation: seated ? .shrug : .reach)
        }
        .alert("删除「\(deleting?.name ?? "")」？", isPresented: Binding(
            get: { deleting != nil }, set: { if !$0 { deleting = nil } }
        ), presenting: deleting) { item in
            Button("取消", role: .cancel) {}
            Button("删除", role: .destructive) { model.removeExercise(item) }
        } message: { _ in
            Text("此动作将从动作库和提醒计划中删除。只想停止提醒，请点「已加入」。")
        }
    }

    private func exerciseRow(_ item: Activity) -> some View {
        HStack(spacing: 8) {
            Button { model.start(item, preparingAt: Date()) } label: {
                HStack(spacing: 10) {
                    Dragon(pose: .activity(item.animation), time: 1.4).frame(width: 46, height: 46)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(item.name + "  ·  " + item.length)
                            .font(.system(size: 14, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.8)
                        Text(item.tip).foregroundStyle(slate).font(.system(size: 12)).fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "play.circle.fill").font(.system(size: 23)).foregroundStyle(green)
                }.foregroundStyle(forest).contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityLabel("开始" + item.name)
            let selected = model.includes(item)
            Button {
                if selected { model.removeFromPlan(item) } else { model.addToPlan(item) }
            } label: {
                HStack(spacing: 3) {
                    Image(systemName: selected ? "checkmark" : "plus")
                    Text(selected ? "已加入" : "加入计划")
                }.font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(selected ? green : .white).frame(width: 82, height: 30)
                    .background(selected ? Kind.exercise.tint : green, in: Capsule())
            }.buttonStyle(.plain)
                .accessibilityLabel((selected ? "从计划移除" : "加入计划") + item.name)
            if !item.builtIn {
                Button { deleting = item } label: {
                    Image(systemName: "trash").frame(width: 20, height: 32).foregroundStyle(slate)
                }.buttonStyle(.plain).help("删除自建动作").accessibilityLabel("删除自建动作" + item.name)
            }
        }
        .padding(.vertical, 6).padding(.horizontal, 11)
        .background(.white, in: RoundedRectangle(cornerRadius: 15))
    }
}

private struct AddExercise: View {
    @ObservedObject var model: Reminders
    @State var animation: Move
    @State private var name = ""
    @State private var tip = ""
    @State private var duration = 30
    @Environment(\.dismiss) private var dismiss

    private var error: String? {
        let title = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if title.count > 10 { return "名称最多 10 个字" }
        if !title.isEmpty && !model.nameAvailable(title) { return "动作库已有这个名称，请换一个" }
        if tip.count > 30 { return "提示最多 30 个字" }
        return nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("添加\(animation.seated ? "坐姿" : "站姿")动作").font(.system(size: 19, weight: .bold))
            HStack(spacing: 12) {
                Dragon(pose: .activity(animation), time: 1.4).frame(width: 78, height: 78)
                Spacer()
                VStack(alignment: .leading, spacing: 7) {
                    Text("奶龙示范动画").font(.system(size: 12)).foregroundStyle(slate)
                    Picker("奶龙示范动画", selection: $animation) {
                        ForEach(Move.templates.filter { $0.seated == animation.seated }, id: \.self) {
                            Text($0.rawValue).tag($0)
                        }
                    }.labelsHidden()
                }.frame(width: 192, alignment: .leading)
            }.padding(.horizontal, 14).padding(.vertical, 4)
                .background(Color(rgb: 0xdff4e9), in: RoundedRectangle(cornerRadius: 16))
            VStack(alignment: .leading, spacing: 6) {
                Text("动作名称")
                TextField("输入名称，最多 10 个字", text: $name)
            }
            VStack(alignment: .leading, spacing: 6) {
                Text("动作提示（选填）")
                TextField(animation.tip, text: $tip)
            }
            HStack {
                Text("跟练时长")
                Spacer()
                Stepper("\(duration) 秒", value: $duration, in: 5...300, step: 5).monospacedDigit()
            }
            Text(error ?? "保存到动作库后，可点「加入计划」单独提醒。提示留空则沿用示范说明。")
                .font(.system(size: 12)).foregroundStyle(error == nil ? slate : .red)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Spacer()
                Button("取消") { dismiss() }.keyboardShortcut(.cancelAction)
                Button("添加") {
                    if model.addExercise(animation, name: name, tip: tip, duration: duration) { dismiss() }
                }.keyboardShortcut(.defaultAction)
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || error != nil)
            }
        }
        .textFieldStyle(.roundedBorder).controlSize(.large)
        .padding(24).frame(width: 380).background(cream)
        .tint(green).environment(\.colorScheme, .light)
    }
}

// Each block's bottom reaches the line at contraction, its top at release.
private struct FallingBlocks: NSViewRepresentable {
    let start: Date
    let stillTime: Double?
    static let speed = 32.0
    static let width = 64.0

    static func column() -> CALayer {
        let strip = CALayer()
        strip.frame = CGRect(x: 0, y: 0, width: width, height: Double(PelvicPhase.duration) * speed)
        for phase in PelvicPhase.phases {
            let blocks = CGMutablePath()
            let highlights = CGMutablePath()
            for i in 0..<phase.count {
                let interval = phase.contraction(i)
                let y = interval.lowerBound * speed
                let rect = CGRect(x: 0, y: y, width: width, height: phase.hold * speed)
                blocks.addRoundedRect(in: rect, cornerWidth: 5, cornerHeight: 5)
                highlights.addRoundedRect(in: CGRect(x: 6, y: y+3, width: width-12, height: 2), cornerWidth: 1, cornerHeight: 1)
            }
            for (path, color) in [(blocks, NSColor(Color(rgb: phase.color))), (highlights, NSColor.white.withAlphaComponent(0.8))] {
                let layer = CAShapeLayer()
                layer.frame = strip.bounds
                layer.path = path
                layer.fillColor = color.cgColor
                strip.addSublayer(layer)
            }
        }
        return strip
    }

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        let mask = CALayer()
        view.layer = mask
        view.wantsLayer = true
        mask.masksToBounds = true
        let strip = Self.column()
        mask.addSublayer(strip)
        if stillTime == nil {
            // One compositor animation, synchronized to the same clock as the pet.
            let scroll = CABasicAnimation(keyPath: "transform.translation.y")
            scroll.fromValue = 3 * Self.speed
            scroll.toValue = -strip.bounds.height
            scroll.beginTime = CACurrentMediaTime() + start.timeIntervalSinceNow - 3
            scroll.duration = Double(PelvicPhase.duration) + 3
            scroll.timingFunction = CAMediaTimingFunction(name: .linear)
            strip.transform = CATransform3DMakeTranslation(0, -strip.bounds.height, 0)
            strip.add(scroll, forKey: "scroll")
        }
        return view
    }

    func updateNSView(_ view: NSView, context: Context) {
        guard let stillTime, let strip = view.layer?.sublayers?.first else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        strip.position.y = strip.bounds.midY - stillTime * Self.speed
        CATransaction.commit()
    }
}

private struct BeatLane: View {
    let session: Session
    let now: Date
    @Environment(\.accessibilityReduceMotion) private var reduce

    var body: some View {
        let guide = session.practice(at: now)
        let color = Color(rgb: PelvicPhase.phases[max(0, guide.index)].color)
        let active = guide.lifting == true
        ZStack(alignment: .top) {
            RoundedRectangle(cornerRadius: 12).fill(Color(rgb: 0xf5f7f8))
            FallingBlocks(start: session.start, stillTime: reduce ? now.timeIntervalSince(session.start) : nil)
                .id(session.start).id(reduce)
                .frame(width: FallingBlocks.width, height: 72)
            HStack(spacing: 1) {
                Image(systemName: "arrowtriangle.right.fill")
                Capsule().frame(height: active ? 3 : 2)
                Image(systemName: "arrowtriangle.left.fill")
            }
            .font(.system(size: 9)).foregroundStyle(active ? color : slate)
            .padding(.horizontal, 3).frame(height: 12).offset(y: 66)
        }
        .frame(width: 94, height: 81)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .allowsHitTesting(false).accessibilityHidden(true)
    }
}

struct ReminderCard: View {
    static let size = CGSize(width: 316, height: 226)
    @ObservedObject var model: Reminders

    var body: some View {
        if let session = model.active ?? model.preparing {
            let item = session.activity
            let guide = session.practice(at: model.now)
            let ready = guide.index < 0
            let left = session.left(model.now)
            let accent = item.pelvicTraining && !ready && left > 0
                ? Color(rgb: PelvicPhase.phases[guide.index].color) : item.kind.ink
            VStack(alignment: .leading, spacing: item.pelvicTraining ? 7 : 8) {
                HStack(spacing: 7) {
                    Image(systemName: item.kind.symbol).foregroundStyle(accent)
                    Text(item.name).font(.system(size: 16, weight: .bold)).lineLimit(1).minimumScaleFactor(0.75)
                    Spacer()
                    Text(clock(left)).font(.system(size: 14, weight: .semibold, design: .rounded)).monospacedDigit()
                    if model.active != nil {
                        Button { model.finish(.skip) } label: {
                            Image(systemName: "xmark.circle.fill").frame(width: 22, height: 22)
                        }.buttonStyle(.plain).foregroundStyle(slate).help("跳过本次").accessibilityLabel("跳过本次")
                    }
                }
                HStack(spacing: 5) {
                    ForEach(guide.steps.indices, id: \.self) { i in
                        Text(guide.steps[i]).lineLimit(1).minimumScaleFactor(0.8)
                            .font(.system(size: 12, weight: .medium))
                            .frame(maxWidth: .infinity, minHeight: 25)
                            .foregroundStyle(i == guide.index || left == 0 ? .white : slate)
                            .background(i == guide.index || left == 0 ? accent : cream, in: Capsule())
                    }
                }
                if item.pelvicTraining && left > 0 {
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 4) {
                                Text(guide.cue).font(.system(size: 18, weight: .bold))
                                Spacer(minLength: 0)
                                Text(guide.counter).monospacedDigit().font(.system(size: 13, weight: .semibold))
                            }.foregroundStyle(accent).lineLimit(1).minimumScaleFactor(0.8)
                            Text("方块触线上提，消失放松")
                                .font(.system(size: 12, weight: .medium))
                            Text(guide.hint ?? "坐稳，放松臀腿。\n上身不动，保持自然呼吸。")
                                .font(.system(size: 12)).foregroundStyle(slate).lineSpacing(2)
                                .lineLimit(2).minimumScaleFactor(0.85)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        BeatLane(session: session, now: model.now)
                    }
                } else {
                    HStack {
                        Text(guide.cue).font(.system(size: 21, weight: .bold))
                        Spacer()
                        Text(guide.counter).monospacedDigit().font(.system(size: 15, weight: .semibold))
                    }.foregroundStyle(accent)
                    Text(guide.hint ?? item.tip).font(.system(size: 13)).lineSpacing(3).foregroundStyle(slate)
                        .lineLimit(2).minimumScaleFactor(0.85)
                        .frame(maxWidth: .infinity, minHeight: 36, alignment: .topLeading)
                }
                GeometryReader { geo in
                    Capsule().fill(accent.opacity(0.13))
                    Capsule().fill(accent).frame(width: geo.size.width * (1 - CGFloat(left) / CGFloat(item.duration)))
                }.frame(height: 5)
                HStack(spacing: 8) {
                    if model.canSnooze {
                        Button("5 分钟后") { model.finish(.later) }.buttonStyle(Pill())
                    }
                    Spacer()
                    if ready {
                        Text(item.summary).font(.system(size: 12)).foregroundStyle(slate)
                    } else {
                        Button { model.finish(.done) } label: {
                            Label(item.kind == .water ? "喝好啦" : "完成", systemImage: "checkmark")
                        }.buttonStyle(Pill(primary: true))
                    }
                }.frame(height: 32)
            }
            .foregroundStyle(forest).padding(15).frame(width: Self.size.width, height: Self.size.height)
            .background(.white, in: RoundedRectangle(cornerRadius: 19, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 19, style: .continuous).strokeBorder(accent.opacity(0.22), lineWidth: 2))
            .environment(\.colorScheme, .light)
        }
    }
}
