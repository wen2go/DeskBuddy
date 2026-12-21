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

enum Move: String, CaseIterable, Codable {
    case reach = "伸个懒腰", shrug = "耸肩放松", knees = "坐姿抬膝", open = "扩胸伸展"
    case toe = "站立提踵", chin = "收下巴", wrist = "手腕拉伸", march = "原地踏步"
    case shoulder = "肩胛后缩", leg = "坐姿伸腿", turn = "左右转头", squat = "椅子坐立"
    case ankle = "脚踝绕环", hip = "站立侧抬腿", heel = "坐姿提踵", core = "收紧核心"
    case push = "靠墙俯卧撑", pelvic = "提肛训练", back = "站立后抬腿", wall = "靠墙静蹲"
    case drink = "喝口水吧", stand = "起来站一会儿"

    static let exercises = allCases.filter { $0.kind == .exercise }
    static let templates = exercises.filter { $0 != .pelvic }
    static let previousPelvicNames = ["夹臀放松", "工位提肛"]

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let name = try container.decode(String.self)
        if Self.previousPelvicNames.contains(name) { self = .pelvic }
        else if let move = Move(rawValue: name) { self = move }
        else { throw DecodingError.dataCorruptedError(in: container, debugDescription: "未知动作 \(name)") }
    }
    var kind: Kind { self == .drink ? .water : self == .stand ? .stand : .exercise }
    var seated: Bool {
        switch self {
        case .reach, .toe, .march, .squat, .hip, .push, .back, .wall, .stand: return false
        default: return true
        }
    }
    var duration: Int { self == .pelvic ? PelvicPhase.duration : self == .stand ? 60 : self == .drink || self == .wall ? 20 : 30 }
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
        case .back: return "扶稳桌边，直腿小幅向后抬，别塌腰，换边。"
        case .wall: return "背贴墙，双脚向前，屈膝到舒适高度停留。"
        case .pelvic: return "坐稳，上身不动，臀腿放松。呼气时轻轻向上提，吸气时放松。"
        case .drink: return "放下鼠标，按口渴程度，慢慢喝几口水。"
        case .stand: return "双脚踩稳，离开椅子站一站，也可以走几步。"
        }
    }
}

struct Activity: Codable, Hashable, Identifiable {
    let animation: Move
    let name: String
    let tip: String
    let duration: Int
    var id: String { builtIn ? "move." + animation.rawValue : "custom." + name }
    var kind: Kind { animation.kind }
    var builtIn: Bool { name == animation.rawValue }
    var pelvicTraining: Bool { animation == .pelvic && builtIn }

    init(_ animation: Move, name: String? = nil, tip: String? = nil, duration: Int? = nil) {
        self.animation = animation
        self.name = name ?? animation.rawValue
        self.tip = tip ?? animation.tip
        self.duration = duration ?? animation.duration
    }

    static let defaults = Move.exercises.map { Activity($0) }
}

enum Slot: Hashable {
    case exercise, water, stand, action(Activity)
    var kind: Kind {
        switch self {
        case .exercise, .action: return .exercise
        case .water: return .water
        case .stand: return .stand
        }
    }
}

struct Selection: Codable {
    let id: String
    var minutes: Int
    var enabled = true
}

struct Session: Hashable {
    let activity: Activity
    let start: Date
    func left(_ now: Date) -> Int {
        max(0, activity.duration - Int(max(0, now.timeIntervalSince(start))))
    }
}

enum PetPose: Hashable {
    case idle, yawn, celebration
    case activity(Move, start: Date? = nil, cycle: Double? = nil)

    var move: Move? {
        if case let .activity(move, _, _) = self { return move }
        return nil
    }
}

final class Reminders: ObservableObject {
    struct Preferences: Codable {
        var minutes: [Kind: Int] = [.exercise: 45, .water: 50, .stand: 60]
        var off: Set<Kind> = []
        var workOnly = false
        var hideIdle = false
        var idlePercent: Int?
        var exercises: [Activity]?
        // nil preserves the previous rotation. An empty selection explicitly stops exercise reminders.
        var plan: [Selection]?
        var counts: [String: Int]?
        var index = 0
        var day = Date.distantPast
        var completed: [Kind: Int] = [:]
        var pauseUntil: Date?

        mutating func migratePelvicTraining() {
            let training = Activity(.pelvic)
            exercises = exercises?.map { item in
                guard item.animation == .pelvic else { return item }
                if item.builtIn || Move.previousPelvicNames.contains(item.name) { return training }
                if item.tip == "坐稳，轻轻夹紧臀部，保持几秒再放松。" {
                    return Activity(.pelvic, name: item.name, duration: item.duration)
                }
                return item
            }
            // Prefer the old guided routine's schedule when both reminders were selected.
            for name in Move.previousPelvicNames.reversed() {
                let old = "move." + name
                if let count = counts?.removeValue(forKey: old) { counts?[training.id, default: 0] += count }
                guard let i = plan?.firstIndex(where: { $0.id == old }), let entry = plan?[i] else { continue }
                if plan?.contains(where: { $0.id == training.id }) == true {
                    plan?.remove(at: i)
                } else {
                    plan?[i] = Selection(id: training.id, minutes: entry.minutes, enabled: entry.enabled)
                }
            }
        }
    }
    enum Result { case done, later, skip }
    private let store: UserDefaults
    private let key = "deskBuddy.settings.v1"
    @Published private(set) var now: Date
    @Published private(set) var prefs: Preferences {
        didSet { if let data = try? JSONEncoder().encode(prefs) { store.set(data, forKey: key) } }
    }
    @Published private(set) var active: Session?
    private var due: [Slot: Date] = [:]
    private var availableAt = Date.distantPast
    private var retry: [Slot: Activity] = [:]
    private var celebrationUntil: Date?

    init(store: UserDefaults = .standard, at date: Date = Date()) {
        self.store = store
        now = date
        var saved = store.data(forKey: key).flatMap { try? JSONDecoder().decode(Preferences.self, from: $0) } ?? Preferences()
        // v1.3 only offered full size or hidden. Upgrade hidden desktops to a mini pet once.
        if saved.idlePercent == nil {
            saved.idlePercent = saved.hideIdle ? 50 : 100
            saved.hideIdle = false
        }
        saved.migratePelvicTraining()
        prefs = saved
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
        if let active {
            if now < active.start { return .yawn }
            return active.pose(at: now)
        }
        if let end = celebrationUntil, now < end { return .celebration }
        if let start = yawnDate, start <= now { return .yawn }
        return .idle
    }
    static let idleRange = 25...100
    var idlePercent: Int { min(Self.idleRange.upperBound, max(Self.idleRange.lowerBound, prefs.idlePercent ?? 100)) }
    func setIdlePercent(_ percent: Int) {
        guard Self.idleRange.contains(percent), percent != idlePercent else { return }
        prefs.idlePercent = percent
    }
    var petPercent: Int {
        if active != nil || pose != .idle { return 100 }
        return prefs.hideIdle || quiet ? 0 : idlePercent
    }
    var showPet: Bool { petPercent > 0 }
    var next: Slot? {
        guard !quiet else { return nil }
        return slots.filter { due[$0] != nil }.min { due[$0]! < due[$1]! }
    }
    var nextDate: Date? {
        guard let kind = next, let date = due[kind] else { return nil }
        return max(availableAt, date)
    }
    func nextTick(panelVisible: Bool) -> Date {
        if let active { return active.nextUpdate(now) }
        if preparing != nil, let date = nextDate { return min(date, now.addingTimeInterval(1)) }
        // Work hours change on the hour. Otherwise only midnight resets the daily counts.
        let unit: Calendar.Component = prefs.workOnly ? .hour : .day
        let boundary = Calendar.current.dateInterval(of: unit, for: now)?.end ?? now.addingTimeInterval(60)
        var update = panelVisible ? now.addingTimeInterval(1) : boundary
        for case let date? in [nextDate, yawnDate, celebrationUntil, prefs.pauseUntil] where date > now {
            update = min(update, date)
        }
        return update
    }
    var exercises: [Activity] { prefs.exercises ?? Activity.defaults }
    var catalogue: [Activity] { [Activity(.pelvic)] + exercises.filter { !$0.pelvicTraining } }
    var removed: [Activity] { Activity.defaults.filter { !exercises.contains($0) } }

    var slots: [Slot] {
        guard let plan = prefs.plan else { return [.exercise, .water, .stand] }
        let library = catalogue
        return plan.compactMap { entry in
            library.first { $0.id == entry.id }.map(Slot.action)
        } + [.water, .stand]
    }
    private func slot(for activity: Activity) -> Slot? {
        switch activity.kind {
        case .water: return .water
        case .stand: return .stand
        case .exercise:
            if includes(activity) { return .action(activity) }
            return prefs.plan == nil && exercises.contains(activity) ? .exercise : nil
        }
    }
    var preparing: Session? {
        guard let date = yawnDate, now >= date, let next, let target = nextDate,
              target > now, let activity = planned(next) else { return nil }
        return Session(activity: activity, start: target)
    }
    var canSnooze: Bool {
        guard !quiet, let active, active.left(now) > 0, let key = slot(for: active.activity) else { return false }
        return enabled(key)
    }
    func includes(_ activity: Activity) -> Bool {
        prefs.plan?.contains { $0.id == activity.id } == true
    }
    func addToPlan(_ activity: Activity) {
        guard catalogue.contains(activity), !includes(activity) else { return }
        let entry = Selection(id: activity.id, minutes: minutes(.exercise))
        if prefs.plan == nil {
            due[.exercise] = nil
            retry[.exercise] = nil
        }
        prefs.plan = [entry] + (prefs.plan ?? [])
        schedule(.action(activity))
    }
    func removeFromPlan(_ activity: Activity) {
        guard includes(activity) else { return }
        if active?.activity == activity { active = nil }
        due[.action(activity)] = nil
        retry[.action(activity)] = nil
        prefs.plan?.removeAll { $0.id == activity.id }
    }
    func restoreRotation() {
        guard prefs.plan?.isEmpty == true else { return }
        prefs.plan = nil
        schedule(.exercise)
    }
    func minutes(_ key: Slot) -> Int {
        if case let .action(activity) = key {
            return prefs.plan?.first { $0.id == activity.id }?.minutes ?? 45
        }
        return prefs.minutes[key.kind, default: 45]
    }
    func enabled(_ key: Slot) -> Bool {
        if case let .action(activity) = key {
            return prefs.plan?.first { $0.id == activity.id }?.enabled == true
        }
        if key == .exercise && (exercises.isEmpty || prefs.plan != nil) { return false }
        return !prefs.off.contains(key.kind)
    }

    func nameAvailable(_ name: String) -> Bool {
        !name.isEmpty && name.count <= 10 && Move(rawValue: name) == nil && !exercises.contains { $0.name == name }
    }
    @discardableResult
    func addExercise(_ animation: Move, name: String, tip: String, duration: Int) -> Bool {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let tip = tip.trimmingCharacters(in: .whitespacesAndNewlines)
        guard Move.templates.contains(animation), nameAvailable(name), tip.count <= 30,
              (5...300).contains(duration) else { return false }
        insertExercise(Activity(animation, name: name, tip: tip.isEmpty ? nil : tip, duration: duration))
        return true
    }
    func restoreExercise(_ activity: Activity) {
        guard removed.contains(activity) else { return }
        insertExercise(activity)
    }
    private func insertExercise(_ activity: Activity) {
        let wasEmpty = exercises.isEmpty
        var updated = prefs
        updated.exercises = [activity] + exercises
        if !wasEmpty { updated.index += 1 }
        prefs = updated
        if wasEmpty { schedule(.exercise) }
    }
    func removeExercise(_ activity: Activity) {
        var list = exercises
        guard let index = list.firstIndex(of: activity) else { return }
        removeFromPlan(activity)
        if active?.activity == activity { finish(.skip) }
        list.remove(at: index)
        // Keep the next exercise in place when an earlier row disappears.
        var updated = prefs
        if index < updated.index { updated.index -= 1 }
        if updated.index >= list.count { updated.index = 0 }
        updated.exercises = list
        updated.counts?[activity.id] = nil
        prefs = updated
        if list.isEmpty || retry[.exercise] == activity { schedule(.exercise) }
    }
    func planned(_ kind: Slot) -> Activity? {
        if let queued = retry[kind] { return queued }
        switch kind {
        case .exercise: return exercises.isEmpty || prefs.plan != nil ? nil : exercises[prefs.index % exercises.count]
        case .action(let activity): return activity
        case .water: return Activity(.drink)
        case .stand: return Activity(.stand)
        }
    }
    private func schedule(_ kind: Slot) {
        retry[kind] = nil
        due[kind] = enabled(kind) ? now.addingTimeInterval(Double(minutes(kind)) * 60) : nil
    }
    private func reset() {
        active = nil
        celebrationUntil = nil
        availableAt = .distantPast
        due.removeAll()
        retry.removeAll()
        slots.forEach(schedule)
    }
    func set(_ kind: Slot, enabled: Bool) {
        if case let .action(activity) = kind {
            guard let i = prefs.plan?.firstIndex(where: { $0.id == activity.id }) else { return }
            prefs.plan?[i].enabled = enabled
        } else if enabled { prefs.off.remove(kind.kind) } else { prefs.off.insert(kind.kind) }
        if !enabled, let session = active, slot(for: session.activity) == kind { active = nil }
        schedule(kind)
    }
    func set(_ kind: Slot, minutes: Int) {
        let value = min(180, max(1, minutes))
        if case let .action(activity) = kind {
            guard let i = prefs.plan?.firstIndex(where: { $0.id == activity.id }) else { return }
            prefs.plan?[i].minutes = value
        } else { prefs.minutes[kind.kind] = value }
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
            prefs.counts = [:]
            prefs.day = now
        }
        if !paused && prefs.pauseUntil != nil { prefs.pauseUntil = nil }
        if wake || missed || gap < -1 || wasQuiet != quiet { reset() }
        if let session = active {
            if now >= session.dismissAt { finish(.skip) }
        } else if let kind = next, let target = nextDate, target <= now, let activity = planned(kind) {
            start(activity)
        }
    }
    func start(_ activity: Activity, preparingAt date: Date? = nil) {
        guard activity.kind != .exercise || catalogue.contains(activity) else { return }
        if let date { now = date }
        if active != nil { finish(.skip) }
        celebrationUntil = nil
        let delay: Double = date != nil && activity.kind == .exercise ? 3 : 0
        active = Session(activity: activity, start: now.addingTimeInterval(delay))
        guard let kind = slot(for: activity) else { return }
        if kind == .exercise && retry[kind] != activity, let index = exercises.firstIndex(of: activity) {
            prefs.index = (index + 1) % exercises.count
        }
        retry[kind] = nil
        due[kind] = nil
    }
    func finish(_ result: Result) {
        guard let session = active else { return }
        let kind = session.activity.kind
        active = nil
        if result == .done {
            prefs.completed[kind, default: 0] += 1
            if kind == .exercise {
                var counts = prefs.counts ?? [:]
                counts[session.activity.id, default: 0] += 1
                prefs.counts = counts
            }
            celebrationUntil = now.addingTimeInterval(3)
        }
        // Keep original deadlines for fair ordering when several reminders are overdue.
        availableAt = now.addingTimeInterval(slots.contains { enabled($0) && minutes($0) == 1 } ? 15 : 90)
        guard let key = slot(for: session.activity) else { return }
        schedule(key)
        if result == .later, enabled(key) {
            retry[key] = session.activity
            due[key] = now.addingTimeInterval(300)
        }
    }
}
