import Foundation
import Combine

enum Kind: String, CaseIterable, Codable {
    case exercise = "工位运动", water = "喝水", stand = "站立"
    var symbol: String {
        switch self {
        case .exercise: return "figure.cooldown"
        case .water: return "drop.fill"
        case .stand: return "figure.stand"
        }
    }
}

enum Move: String, CaseIterable {
    case reach = "伸个懒腰", shrug = "耸肩放松", knees = "坐姿抬膝", open = "扩胸伸展"
    case toe = "站立提踵", chin = "收下巴", wrist = "手腕拉伸", march = "原地踏步"
    case shoulder = "肩胛后缩", leg = "坐姿伸腿", turn = "左右转头", squat = "椅子坐立"
    case ankle = "脚踝绕环", hip = "站立侧抬腿", heel = "坐姿提踵", core = "收紧核心"
    case push = "靠墙俯卧撑", squeeze = "夹臀放松", back = "站立后抬腿", wall = "靠墙静蹲"
    case drink = "喝口水吧", stand = "起来站一会儿"

    static let exercises = allCases.filter { $0.kind == .exercise }
    var kind: Kind { self == .drink ? .water : self == .stand ? .stand : .exercise }
    var seated: Bool {
        switch self {
        case .reach, .toe, .march, .squat, .hip, .push, .back, .wall, .stand: return false
        default: return true
        }
    }
    var duration: Int { self == .stand ? 60 : self == .drink || self == .wall ? 20 : 30 }
    var tip: String {
        switch self {
        case .reach: return "站稳，双手向上伸，放松肩膀再落下。"
        case .shrug: return "双肩向耳朵靠近，停一下，再慢慢放松。"
        case .knees: return "坐直，左右膝盖交替抬起，慢慢放下。"
        case .open: return "坐直，手臂向两侧打开，轻轻挺胸。"
        case .toe: return "扶稳桌边，双脚跟慢慢抬起、落下。"
        case .chin: return "平视前方，下巴水平向后收，再放松。"
        case .wrist: return "伸直手臂，另一手轻拉手掌，左右换边。"
        case .march: return "站稳后交替抬膝，轻轻落脚，自然摆臂。"
        case .shoulder: return "屈肘，肩胛骨向后下方轻收，再放松。"
        case .leg: return "坐稳，缓慢伸直一条腿再放下，左右交替。"
        case .turn: return "肩膀放松，慢慢左右转头，别转到痛。"
        case .squat: return "换稳固无轮椅，双脚踩实，慢慢站起坐下。"
        case .ankle: return "坐稳抬脚，脚尖缓慢画圈，换脚换方向。"
        case .hip: return "扶稳桌边，一条腿向侧面抬起，左右交替。"
        case .heel: return "坐稳，前脚掌踩地，慢慢抬起再放下脚跟。"
        case .core: return "坐直，轻收腹部，保持自然呼吸，再放松。"
        case .push: return "双掌扶墙，身体挺直，缓慢屈肘再推回。"
        case .squeeze: return "坐稳，轻轻夹紧臀部，保持几秒再放松。"
        case .back: return "扶稳桌边，直腿小幅向后抬，别塌腰，换边。"
        case .wall: return "背贴墙，双脚向前，屈膝到舒适高度停留。"
        case .drink: return "放下鼠标，按口渴程度，慢慢喝几口水。"
        case .stand: return "双脚踩稳，离开椅子站一站，也可以走几步。"
        }
    }
}

struct Session: Hashable {
    let move: Move
    let start: Date
    func left(_ now: Date) -> Int {
        max(0, move.duration - Int(max(0, now.timeIntervalSince(start))))
    }
}

enum PetPose: Hashable {
    case idle, yawn, celebration
    case activity(Move, start: Date? = nil)

    var move: Move? {
        if case let .activity(move, _) = self { return move }
        return nil
    }
}

final class Reminders: ObservableObject {
    struct Preferences: Codable {
        var minutes: [Kind: Int] = [.exercise: 45, .water: 50, .stand: 60]
        var off: Set<Kind> = []
        var workOnly = false
        var hideIdle = false
        var index = 0
        var day = Date.distantPast
        var completed: [Kind: Int] = [:]
        var pauseUntil: Date?
    }
    enum Result { case done, later, skip }
    private let store: UserDefaults
    private let key = "deskBuddy.settings.v1"
    @Published private(set) var now: Date
    @Published private(set) var prefs: Preferences {
        didSet { if let data = try? JSONEncoder().encode(prefs) { store.set(data, forKey: key) } }
    }
    @Published private(set) var active: Session?
    private var due: [Kind: Date] = [:]
    private var availableAt = Date.distantPast
    private var retry: [Kind: Move] = [:]
    private var celebrationUntil: Date?

    init(store: UserDefaults = .standard, at date: Date = Date()) {
        self.store = store
        now = date
        prefs = store.data(forKey: key).flatMap { try? JSONDecoder().decode(Preferences.self, from: $0) } ?? Preferences()
        reset()
        tick(date)
    }

    var paused: Bool { (prefs.pauseUntil ?? .distantPast) > now }
    var offHours: Bool {
        let c = Calendar.current
        return prefs.workOnly && (c.isDateInWeekend(now) || !(9..<18).contains(c.component(.hour, from: now)))
    }
    var quiet: Bool { paused || offHours }
    private var yawnDate: Date? {
        guard active == nil, let kind = next, kind != .water else { return nil }
        return nextDate?.addingTimeInterval(-3)
    }
    var pose: PetPose {
        if let active { return .activity(active.move, start: active.start) }
        if let end = celebrationUntil, now < end { return .celebration }
        if let start = yawnDate, start <= now { return .yawn }
        return .idle
    }
    var showPet: Bool { pose != .idle || (!prefs.hideIdle && !quiet) }
    var next: Kind? {
        guard !quiet else { return nil }
        return Kind.allCases.filter { due[$0] != nil }.min { due[$0]! < due[$1]! }
    }
    var nextDate: Date? {
        guard let kind = next, let date = due[kind] else { return nil }
        return max(availableAt, date)
    }
    func nextTick(panelVisible: Bool) -> Date {
        if active != nil { return now.addingTimeInterval(1) }
        // Work hours change on the hour. Otherwise only midnight resets the daily counts.
        let unit: Calendar.Component = prefs.workOnly ? .hour : .day
        let boundary = Calendar.current.dateInterval(of: unit, for: now)?.end ?? now.addingTimeInterval(60)
        var update = panelVisible ? now.addingTimeInterval(1) : boundary
        for case let date? in [nextDate, yawnDate, celebrationUntil, prefs.pauseUntil] where date > now {
            update = min(update, date)
        }
        return update
    }
    func planned(_ kind: Kind) -> Move {
        if let queued = retry[kind] { return queued }
        switch kind {
        case .exercise: return Move.exercises[prefs.index % Move.exercises.count]
        case .water: return .drink
        case .stand: return .stand
        }
    }
    private func schedule(_ kind: Kind) {
        retry[kind] = nil
        due[kind] = prefs.off.contains(kind) ? nil : now.addingTimeInterval(Double(prefs.minutes[kind, default: 45]) * 60)
    }
    private func reset() {
        active = nil
        celebrationUntil = nil
        availableAt = .distantPast
        Kind.allCases.forEach(schedule)
    }
    func set(_ kind: Kind, enabled: Bool) {
        if enabled { prefs.off.remove(kind) } else { prefs.off.insert(kind) }
        if !enabled && active?.move.kind == kind { active = nil }
        schedule(kind)
    }
    func set(_ kind: Kind, minutes: Int) {
        prefs.minutes[kind] = min(180, max(1, minutes))
        schedule(kind)
    }
    func workOnly(_ on: Bool) {
        let wasQuiet = quiet
        prefs.workOnly = on
        if wasQuiet != quiet { reset() }
    }
    func hideIdle(_ hide: Bool) { prefs.hideIdle = hide }
    func togglePause() {
        prefs.pauseUntil = paused ? nil : now.addingTimeInterval(3600)
        reset()
    }
    func tick(_ date: Date, wake: Bool = false) {
        let gap = date.timeIntervalSince(now)
        let missed = gap > 90 && date.timeIntervalSince(nextTick(panelVisible: false)) > 90
        let wasQuiet = quiet
        now = date
        if !Calendar.current.isDate(prefs.day, inSameDayAs: now) {
            prefs.completed = [:]
            prefs.day = now
        }
        if !paused && prefs.pauseUntil != nil { prefs.pauseUntil = nil }
        if wake || missed || gap < -1 || wasQuiet != quiet { reset() }
        if let session = active {
            if session.left(now) == 0 { finish(.skip) }
        } else if let kind = next, let target = nextDate, target <= now {
            start(planned(kind))
        }
    }
    func start(_ move: Move) {
        if active != nil { finish(.skip) }
        celebrationUntil = nil
        active = Session(move: move, start: now)
        let kind = move.kind
        if kind == .exercise && retry[kind] != move, let index = Move.exercises.firstIndex(of: move) {
            prefs.index = (index + 1) % Move.exercises.count
        }
        retry[kind] = nil
        due[kind] = nil
    }
    func finish(_ result: Result) {
        guard let session = active else { return }
        let kind = session.move.kind
        active = nil
        if result == .done {
            prefs.completed[kind, default: 0] += 1
            celebrationUntil = now.addingTimeInterval(3)
        }
        // Keep original deadlines for fair ordering when several reminders are overdue.
        availableAt = now.addingTimeInterval(prefs.minutes.values.contains(1) ? 15 : 90)
        schedule(kind)
        if result == .later, !prefs.off.contains(kind) {
            retry[kind] = session.move
            due[kind] = now.addingTimeInterval(300)
        }
    }
}
