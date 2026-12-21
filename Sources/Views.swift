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

private struct Meadow: View {
    @ObservedObject var model: Reminders
    var snapshotTime: Double?

    private var caption: String {
        if let s = model.active { return "跟着奶龙做  ·  " + s.move.kind.rawValue }
        if model.paused { return "会议模式  ·  剩余时间" }
        if model.offHours { return "奶龙下班了" }
        return model.next.map { "下次提醒  ·  " + $0.rawValue } ?? "提醒已关闭"
    }
    private var headline: String {
        if let s = model.active { return clock(s.left(model.now)) }
        if model.paused, let end = model.prefs.pauseUntil { return clock(Int(ceil(end.timeIntervalSince(model.now)))) }
        if let date = model.nextDate { return clock(max(0, Int(ceil(date.timeIntervalSince(model.now))))) }
        return "休息中"
    }
    private var detail: String {
        if let s = model.active { return s.move.rawValue }
        if model.paused { return "暂停提醒，安心开会" }
        if model.offHours { return "工作日 09:00 再见" }
        return model.next.map { model.planned($0).rawValue + "  ·  " + String(model.planned($0).duration) + " 秒" } ?? "随时可以手动跟练"
    }

    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 5) {
                Label(caption, systemImage: model.quiet ? "moon.zzz.fill" : "bell.fill")
                    .font(.system(size: 13, weight: .semibold))
                Text(headline).font(.system(size: 44, weight: .bold, design: .rounded)).monospacedDigit()
                Text(detail).font(.system(size: 13, weight: .medium))
            }
            .foregroundStyle(forest).padding(.leading, 23)
            Spacer(minLength: 0)
            Group {
                if let snapshotTime { Dragon(move: model.active?.move, time: snapshotTime) }
                else { LiveDragon(session: model.active) }
            }.frame(width: 156, height: 156).padding(.trailing, 28)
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
    @State private var seated = true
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
                if library { catalogue } else { schedule }
            }.frame(height: 293, alignment: .top)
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
        VStack(spacing: 10) {
            VStack(spacing: 0) {
                ForEach(Kind.allCases, id: \.self) { kind in
                    if kind != .exercise { Divider().padding(.leading, 54) }
                    row(kind)
                }
            }.padding(.horizontal, 14).background(.white, in: RoundedRectangle(cornerRadius: 18))
            VStack(spacing: 4) {
                Toggle("仅工作日 09:00–18:00 提醒", isOn: Binding(get: { model.prefs.workOnly }, set: model.workOnly))
                Toggle("只在提醒时显示桌宠", isOn: Binding(get: { model.prefs.hideIdle }, set: model.hideIdle))
            }
            .toggleStyle(.switch).controlSize(.small).font(.system(size: 13, weight: .medium))
            .foregroundStyle(forest).padding(.horizontal, 15).frame(height: 76)
            .background(.white, in: RoundedRectangle(cornerRadius: 18))
        }
    }
    private func row(_ kind: Kind) -> some View {
        let enabled = !model.prefs.off.contains(kind)
        let count = model.prefs.completed[kind, default: 0]
        return HStack(spacing: 11) {
            kind.badge
            VStack(alignment: .leading, spacing: 4) {
                Text(kind.rawValue).font(.system(size: 15, weight: .semibold)).foregroundStyle(forest)
                Text("今日完成 \(count) 次").font(.system(size: 12)).foregroundStyle(slate)
            }.frame(minWidth: 83, alignment: .leading)
            Spacer(minLength: 0)
            Menu {
                ForEach(choices, id: \.self) { value in
                    Button {
                        model.set(kind, minutes: value)
                    } label: {
                        if model.prefs.minutes[kind] == value { Label("\(value) 分钟", systemImage: "checkmark") }
                        else { Text("\(value) 分钟") }
                    }
                }
            } label: {
                HStack(spacing: 4) {
                    Text("\(model.prefs.minutes[kind, default: 45]) 分钟").monospacedDigit()
                    Image(systemName: "chevron.down").font(.system(size: 10, weight: .bold))
                }.frame(width: 86, height: 31).background(cream, in: RoundedRectangle(cornerRadius: 9))
            }.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
                .foregroundStyle(forest).accessibilityLabel(kind.rawValue + "提醒间隔")
            Button {
                model.start(model.planned(kind))
            } label: {
                Image(systemName: "play.fill").font(.system(size: 12, weight: .bold))
                    .foregroundStyle(kind.ink).frame(width: 32, height: 32).background(kind.tint, in: Circle())
            }.buttonStyle(.plain).help("立即开始" + kind.rawValue).accessibilityLabel("立即开始" + kind.rawValue)
            Toggle(kind.rawValue, isOn: Binding(get: { enabled }, set: { model.set(kind, enabled: $0) }))
                .labelsHidden().toggleStyle(.switch).controlSize(.small)
        }.frame(height: 68)
    }

    private var catalogue: some View {
        VStack(spacing: 9) {
            Picker("动作类型", selection: $seated) {
                Text("坐姿练习").tag(true)
                Text("站姿练习").tag(false)
            }.pickerStyle(.segmented).labelsHidden()
            ScrollView {
                LazyVStack(spacing: 8) {
                    ForEach(Move.exercises.filter { $0.seated == seated }, id: \.self) { move in
                        Button { model.start(move) } label: {
                            HStack(spacing: 10) {
                                Dragon(move: move, time: 1.4).frame(width: 55, height: 55)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(move.rawValue + "   ·   \(move.duration) 秒").font(.system(size: 14, weight: .semibold))
                                    Text(move.tip).foregroundStyle(slate).font(.system(size: 12)).fixedSize(horizontal: false, vertical: true)
                                }
                                Spacer(minLength: 0)
                                Image(systemName: "play.circle.fill").font(.system(size: 23)).foregroundStyle(green)
                            }
                            .foregroundStyle(forest).padding(.vertical, 6).padding(.horizontal, 11)
                            .background(.white, in: RoundedRectangle(cornerRadius: 15))
                        }.buttonStyle(.plain)
                    }
                }
            }
        }
    }
}

struct ReminderCard: View {
    @ObservedObject var model: Reminders
    var body: some View {
        if let session = model.active {
            let move = session.move
            let left = session.left(model.now)
            VStack(alignment: .leading, spacing: 9) {
                HStack(spacing: 8) {
                    Image(systemName: move.kind.symbol).foregroundStyle(move.kind.ink)
                    Text(move.rawValue).font(.system(size: 16, weight: .bold))
                    Spacer()
                    Text("\(left) 秒").monospacedDigit().font(.system(size: 13, weight: .semibold))
                    Button { model.finish(.skip) } label: {
                        Image(systemName: "xmark.circle.fill").frame(width: 22, height: 22)
                    }.buttonStyle(.plain).foregroundStyle(slate).help("跳过本次").accessibilityLabel("跳过本次")
                }
                Text(move.tip).font(.system(size: 13)).lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true).frame(height: 37, alignment: .topLeading)
                GeometryReader { geo in
                    Capsule().fill(move.kind.tint)
                    Capsule().fill(move.kind.ink).frame(width: geo.size.width * CGFloat(left) / CGFloat(move.duration))
                }.frame(height: 4)
                HStack(spacing: 8) {
                    if !model.prefs.off.contains(move.kind) && !model.quiet {
                        Button("5 分钟后") { model.finish(.later) }.buttonStyle(Pill())
                    }
                    Spacer()
                    Button { model.finish(.done) } label: {
                        Label(move == .drink ? "喝好啦" : "完成", systemImage: "checkmark")
                    }.buttonStyle(Pill(primary: true))
                }
            }
            .foregroundStyle(forest).padding(15).frame(width: 284, height: 156)
            .background(.white, in: RoundedRectangle(cornerRadius: 19, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 19, style: .continuous).strokeBorder(move.kind.tint, lineWidth: 2))
            .environment(\.colorScheme, .light)
        }
    }
}
