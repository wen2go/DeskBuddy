import Foundation

extension Move {
    var period: Double {
        switch self {
        case .march: return 6 / 1.4
        case .knees, .leg, .turn, .hip, .back: return 2 / 0.55
        case .toe, .heel: return 2
        case .squat: return 4
        case .ankle: return 2 * .pi / 0.78
        case .wrist: return 2 * .pi / 0.7
        case .stand: return 7
        default: return 3.6
        }
    }
    var steps: [String] {
        switch self {
        case .reach: return ["双手上伸", "放松落下"]
        case .shrug: return ["向上耸肩", "慢慢放松"]
        case .knees: return ["抬右膝", "换左膝"]
        case .open: return ["双臂打开", "缓慢收回"]
        case .toe, .heel: return ["提起脚跟", "轻轻落下"]
        case .chin: return ["下巴后收", "放松回正"]
        case .wrist: return ["伸直一侧手臂", "换另一侧"]
        case .march: return ["迈右脚", "迈左脚"]
        case .shoulder: return ["肩胛后收", "放松肩背"]
        case .leg: return ["伸直右腿", "换左腿"]
        case .turn: return ["向右转头", "向左转头"]
        case .squat: return ["慢慢起身", "缓缓坐下"]
        case .ankle: return ["右脚绕环", "左脚绕环"]
        case .hip: return ["右腿侧抬", "左腿侧抬"]
        case .core: return ["轻收腹部", "慢慢放松"]
        case .push: return ["屈肘靠近", "推墙回正"]
        case .pelvic: return ["轻轻上提", "充分放松"]
        case .back: return ["右腿后抬", "左腿后抬"]
        case .wall: return ["背部贴墙", "保持姿势", "准备起身"]
        case .stand: return ["慢慢站起", "站稳放松", "准备结束"]
        case .drink: return ["拿起水杯", "小口慢饮", "放下水杯"]
        }
    }
}

struct PelvicPhase {
    let name: String
    let count: Int
    let first: Double
    let period: Double
    let hold: Double
    let cue: String
    let hint: String
    let color: Int

    var end: Double { first + Double(count) * period }
    func contraction(_ index: Int) -> Range<Double> {
        let onset = first + Double(index) * period
        return onset..<(onset + hold)
    }
    static let phases: [PelvicPhase] = {
        let slow = PelvicPhase(name: "慢收", count: 15, first: 1, period: 2, hold: 1,
            cue: "轻提并保持", hint: "轻提 1 秒，放松 1 秒。\n上身保持不动，自然呼吸。", color: 0x13715d)
        let quick = PelvicPhase(name: "快提", count: 25, first: slow.end + 2, period: 1.2, hold: 0.5,
            cue: "快速上提", hint: "轻提 0.5 秒，放松 0.7 秒。\n自然呼吸，跟不上可以跳拍。", color: 0x6054b4)
        let sustained = PelvicPhase(name: "保持", count: 10, first: quick.end + 2, period: 2.5, hold: 1.5,
            cue: "上提保持住", hint: "保持 1.5 秒，放松 1 秒。\n臀腿放松，不要憋气。", color: 0xa85b19)
        return [slow, quick, sustained]
    }()
    static let duration = Int(phases.last!.end.rounded(.up))
    static let steps = phases.map { "\($0.name) \($0.count) 次" }
    static let total = phases.reduce(0) { $0 + $1.count }
    static func index(at t: Double) -> Int {
        phases.firstIndex { t < $0.end } ?? phases.count - 1
    }
}

struct Practice {
    let steps: [String]
    let index: Int
    let cue: String
    let counter: String
    let nextChange: Double
    var hint: String?
    var lifting: Bool?
}

extension Session {
    private var move: Move { activity.animation }
    private var duration: Double { Double(activity.duration) }
    private var cycles: Int { max(1, Int((duration / move.period).rounded())) }

    var dismissAt: Date { start.addingTimeInterval(duration + (activity.pelvicTraining ? 4 : 0)) }

    func pose(at now: Date) -> PetPose {
        if activity.pelvicTraining {
            if left(now) == 0 { return .idle }
            let phase = PelvicPhase.phases[PelvicPhase.index(at: now.timeIntervalSince(start) + 0.000001)]
            return .activity(move, start: start.addingTimeInterval(phase.first), cycle: phase.period)
        }
        let fixed = move == .wall || move.kind != .exercise
        return .activity(move, start: start, cycle: fixed ? nil : duration / Double(cycles))
    }

    func practice(at now: Date) -> Practice {
        let t = now.timeIntervalSince(start)
        let steps = activity.pelvicTraining ? PelvicPhase.steps : move.steps
        if t < 0 {
            return Practice(steps: steps, index: -1, cue: "准备开始", counter: "\(Int(ceil(-t))) 秒", nextChange: 0)
        }
        if activity.pelvicTraining {
            let elapsed = t + 0.000001 // Date can round a fractional deadline down.
            let i = PelvicPhase.index(at: elapsed)
            let p = PelvicPhase.phases[i]
            let prior = PelvicPhase.phases.prefix(i).reduce(0) { $0 + $1.count }
            let total = PelvicPhase.total
            if t >= duration {
                return Practice(steps: steps, index: i, cue: "跟练结束", counter: "\(total) / \(total) 次",
                                nextChange: dismissAt.timeIntervalSince(start), hint: "放松一下，恢复自然呼吸。\n点「完成」记录本次跟练。")
            }
            if elapsed < p.first {
                return Practice(steps: steps, index: i, cue: "准备" + p.name, counter: "\(prior) / \(total) 次",
                                nextChange: p.first, hint: p.hint)
            }
            let n = Int((elapsed - p.first) / p.period)
            let interval = p.contraction(n)
            let lift = interval.contains(elapsed)
            return Practice(steps: steps, index: i, cue: lift ? p.cue : "充分放松",
                            counter: "\(prior + n + 1) / \(total) 次",
                            nextChange: min(duration, lift ? interval.upperBound : interval.lowerBound + p.period),
                            hint: p.hint, lifting: lift)
        }
        if move == .wall || move.kind != .exercise {
            let edge = min(2, duration / 3)
            let index = t < edge ? 0 : t < duration - edge ? 1 : 2
            return Practice(steps: steps, index: index, cue: steps[index], counter: "第 \(index + 1) / 3 步",
                            nextChange: [edge, duration - edge, duration][index])
        }
        let total = cycles * (move == .march ? 3 : 1)
        let half = duration / Double(total * 2)
        let beat = min(total * 2 - 1, Int((t + 0.000001) / half))
        let index = beat % 2
        return Practice(steps: steps, index: index, cue: steps[index], counter: "第 \(beat / 2 + 1) / \(total) 轮",
                        nextChange: Double(beat + 1) * half)
    }

    func nextUpdate(_ now: Date) -> Date {
        if left(now) == 0 { return dismissAt }
        let second = floor(now.timeIntervalSince(start)) + 1
        return start.addingTimeInterval(min(second, practice(at: now).nextChange))
    }
}
