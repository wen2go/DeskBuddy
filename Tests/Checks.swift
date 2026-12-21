import Foundation
import CoreGraphics

@main struct Checks {
    static func main() {
        let name = "DeskBuddy.tests." + UUID().uuidString
        let store = UserDefaults(suiteName: name)!
        defer { store.removePersistentDomain(forName: name) }
        let start = Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 18, hour: 10))!
        let sleeping = Reminders(store: store, at: start)
        func scheduled() -> Date { sleeping.nextTick(panelVisible: false) }
        assert(sleeping.nextTick(panelVisible: true) == start.addingTimeInterval(1))
        sleeping.hideIdle(true)
        assert(!sleeping.showPet && scheduled() == start.addingTimeInterval(45*60 - 3))
        sleeping.tick(scheduled())
        assert(sleeping.showPet && sleeping.pose == .yawn && sleeping.active == nil)
        for countdown in [3, 2, 1] {
            assert(sleeping.preparing?.practice(at: sleeping.now).counter == "\(countdown) 秒")
            sleeping.tick(scheduled())
        }
        assert(sleeping.active?.activity.animation == .reach && scheduled() == sleeping.now.addingTimeInterval(1))
        sleeping.finish(.later)
        assert(sleeping.pose == .idle && !sleeping.showPet)
        sleeping.tick(scheduled())
        assert(sleeping.pose == .yawn)
        sleeping.tick(sleeping.nextDate!)
        assert(sleeping.active?.activity.animation == .reach)
        sleeping.finish(.done)
        assert(sleeping.pose == .celebration && sleeping.showPet)
        assert(scheduled() == sleeping.now.addingTimeInterval(3))
        sleeping.tick(scheduled())
        assert(sleeping.pose == .idle && !sleeping.showPet)
        sleeping.set(.water, minutes: 1)
        assert(scheduled() == sleeping.nextDate)
        sleeping.tick(scheduled())
        assert(sleeping.pose.move == .drink)
        sleeping.finish(.done)
        assert(sleeping.pose == .celebration)
        sleeping.start(Activity(.shrug))
        assert(sleeping.pose.move == .shrug)
        sleeping.finish(.skip)
        assert(sleeping.pose == .idle)
        sleeping.set(.water, minutes: 50)
        sleeping.set(.stand, minutes: 1)
        sleeping.tick(scheduled())
        assert(sleeping.pose == .yawn)
        sleeping.togglePause()
        assert(sleeping.pose == .idle && !sleeping.showPet)
        sleeping.set(.stand, minutes: 60)
        assert(scheduled() == sleeping.now.addingTimeInterval(3600))
        sleeping.tick(scheduled())
        assert(!sleeping.paused && scheduled() == sleeping.now.addingTimeInterval(45*60 - 3))
        for kind in sleeping.slots { sleeping.set(kind, enabled: false) }
        assert(scheduled() == Calendar.current.dateInterval(of: .day, for: sleeping.now)!.end)
        sleeping.workOnly(true)
        assert(scheduled() == Calendar.current.dateInterval(of: .hour, for: sleeping.now)!.end)
        sleeping.tick(scheduled(), wake: true)
        assert(sleeping.active == nil)
        store.removePersistentDomain(forName: name)

        var now = start
        let m = Reminders(store: store, at: now)
        func advance(_ seconds: Int) {
            for _ in 0..<seconds { now.addTimeInterval(1); m.tick(now) }
        }
        assert(m.nextDate == start.addingTimeInterval(45*60))
        advance(45*60)
        assert(m.active?.activity.animation == .reach)
        m.finish(.later)
        advance(299)
        assert(m.active == nil)
        advance(1)
        assert(m.active?.activity.animation == .reach)
        m.finish(.done)
        assert(m.prefs.completed[.exercise] == 1)
        assert(m.planned(.exercise)?.animation == .shrug)
        advance(89)
        assert(m.active == nil)
        advance(1)
        assert(m.active?.activity.animation == .drink)
        advance(20)
        assert(m.active == nil && m.prefs.completed[.water] == nil)
        m.set(.stand, enabled: false)
        m.set(.water, minutes: 10)
        m.togglePause()
        advance(3599)
        assert(m.next == nil && !m.showPet)
        advance(1)
        assert(!m.paused && m.nextDate == now.addingTimeInterval(600))
        m.hideIdle(true)
        assert(!m.showPet)
        m.start(Activity(.turn))
        assert(m.showPet)
        m.finish(.skip)
        assert(!m.showPet)
        let reloaded = Reminders(store: store, at: now)
        assert(reloaded.prefs.minutes[.water] == 10 && reloaded.prefs.off.contains(.stand))
        assert(reloaded.prefs.completed[.exercise] == 1 && reloaded.prefs.hideIdle)
        m.workOnly(true)
        now = Calendar.current.date(bySettingHour: 18, minute: 0, second: 0, of: now)!
        m.tick(now)
        assert(m.offHours && !m.showPet)
        now.addTimeInterval(17*3600)
        m.tick(now, wake: true)
        assert(m.offHours && m.prefs.completed.isEmpty)
        m.workOnly(false)
        assert(m.active == nil && m.nextDate == now.addingTimeInterval(600))
        for kind in m.slots { m.set(kind, enabled: true); m.set(kind, minutes: 1) }
        var seen = Set<Kind>()
        for _ in 0..<240 {
            advance(1)
            if let s = m.active { seen.insert(s.activity.kind) }
        }
        assert(seen.count == 3)
        now.addTimeInterval(800)
        m.tick(now, wake: true)
        assert(m.active == nil && m.nextDate == now.addingTimeInterval(60))
        for kind in m.slots { m.set(kind, enabled: false) }
        assert(m.next == nil)
        for move in Move.allCases {
            m.start(Activity(move))
            assert(m.active?.activity.animation == move)
            advance(move.duration)
            if move == .pelvic {
                assert(m.active?.left(now) == 0 && !m.canSnooze)
                assert(m.nextTick(panelVisible: false) == now.addingTimeInterval(4))
                advance(4)
            }
            assert(m.active == nil && m.next == nil && m.pose == .idle)
        }
        checkCustomization(store: store, at: start)
        checkPetLayout()
        store.removePersistentDomain(forName: name)
        checkPlan(store: store, at: start)
        checkPractice(at: start)
        checkPelvicUpgrade(store: store, at: start)
        print("PASS · background deadlines, \(Move.allCases.count) activities, yawn, celebration, intervals, rotation, collisions, completion, pause, snooze, wake, hours, persistence")
    }

    static func checkPlan(store: UserDefaults, at start: Date) {
        let m = Reminders(store: store, at: start)
        let a = Activity(.shrug), b = Activity(.march)
        m.set(.exercise, minutes: 15)
        m.set(.water, minutes: 40)
        m.addToPlan(a)
        m.set(.action(a), minutes: 1)
        m.addToPlan(b)
        m.addToPlan(b)
        assert(m.slots == [.action(b), .action(a), .water, .stand])
        assert(m.planned(.exercise) == nil && m.minutes(.action(b)) == 15)
        assert(m.next == .action(a) && m.nextDate == start.addingTimeInterval(60))
        m.set(.action(b), minutes: 1)
        m.tick(start.addingTimeInterval(60))
        assert(m.active?.activity == b && m.canSnooze)
        m.finish(.later)
        m.tick(start.addingTimeInterval(75))
        assert(m.active?.activity == a)
        m.finish(.done)
        assert(m.prefs.counts?[a.id] == 1 && m.prefs.completed[.exercise] == 1)
        m.set(.action(a), enabled: false)
        assert(m.next == .action(b) && m.nextDate == start.addingTimeInterval(360))
        m.removeFromPlan(b)
        assert(m.catalogue.contains(b) && m.next == .water && m.nextDate == start.addingTimeInterval(2400))
        m.start(b)
        assert(!m.canSnooze)
        m.finish(.skip)
        let saved = Reminders(store: store, at: start)
        assert(saved.slots == [.action(a), .water, .stand] && !saved.enabled(.action(a)))
        assert(saved.minutes(.action(a)) == 1 && saved.prefs.counts?[a.id] == 1)
        saved.set(.action(a), enabled: true)
        saved.tick(saved.nextDate!)
        assert(saved.active?.activity == a)
        saved.removeFromPlan(a)
        assert(saved.active == nil && saved.next == .water && saved.catalogue.contains(a))
        assert(Reminders(store: store, at: start).slots == [.water, .stand])
        saved.restoreRotation()
        assert(saved.next == .exercise && saved.minutes(.exercise) == 15)
        assert(saved.addExercise(.shrug, name: "我的动作", tip: "慢一点", duration: 35))
        let custom = saved.exercises.first!
        saved.addToPlan(custom)
        saved.removeExercise(custom)
        assert(!saved.includes(custom) && saved.slots == [.water, .stand])
        print("PASS · individual schedules, simultaneous deadlines, snooze, remove, persistence, rotation recovery")
    }

    static func checkPractice(at start: Date) {
        var lifts = [Double]()
        var releases = [Double]()
        for move in Move.allCases {
            let s = Session(activity: Activity(move), start: start)
            var now = start.addingTimeInterval(-3)
            var changes = 0
            while s.left(now) > 0 {
                let guide = s.practice(at: now)
                assert(now < start ? guide.index == -1 : guide.steps.indices.contains(guide.index))
                if move == .pelvic, let lifting = guide.lifting {
                    if lifting && lifts.count == releases.count { lifts.append(now.timeIntervalSince(start)) }
                    if !lifting && releases.count < lifts.count { releases.append(now.timeIntervalSince(start)) }
                    assert(guide.counter == "\(lifts.count) / 50 次")
                }
                let next = s.nextUpdate(now)
                assert(next > now && next.timeIntervalSince(now) <= 1.001)
                now = next
                changes += 1
                assert(changes <= 4 * move.duration + 3)
            }
            assert(now == start.addingTimeInterval(Double(move.duration)))
        }
        let s = Session(activity: Activity(.pelvic), start: start)
        func cue(_ seconds: Double) -> Practice { s.practice(at: start.addingTimeInterval(seconds)) }
        assert(s.activity.duration == 90 && lifts.count == 50 && releases.count == 50)
        let blocks = PelvicPhase.phases.flatMap { phase in (0..<phase.count).map(phase.contraction) }
        assert(blocks.count == lifts.count)
        for (i, block) in blocks.enumerated() {
            assert(abs(block.lowerBound - lifts[i]) < 0.00001)
            assert(abs(block.upperBound - releases[i]) < 0.00001)
            assert(cue(block.lowerBound).lifting == true && cue(block.upperBound).lifting == false)
        }
        for (range, first, period, hold) in [(0..<15, 1.0, 2.0, 1.0), (15..<40, 33.0, 1.2, 0.5), (40..<50, 65.0, 2.5, 1.5)] {
            let pose = PetPose.activity(.pelvic, start: start.addingTimeInterval(first), cycle: period)
            for index in range {
                let expected = first + Double(index - range.lowerBound) * period
                assert(abs(lifts[index] - expected) < 0.00001)
                assert(abs(releases[index] - expected - hold) < 0.00001)
                assert(s.pose(at: start.addingTimeInterval(expected)) == pose)
            }
        }
        assert(cue(0).steps == ["慢收 15 次", "快提 25 次", "保持 10 次"])
        assert(cue(0).counter == "0 / 50 次" && cue(1.5).lifting == true && cue(2.2).lifting == false)
        assert(cue(31).counter == "15 / 50 次" && cue(32.99).lifting == nil)
        assert(cue(63).counter == "40 / 50 次" && cue(64.99).lifting == nil)
        assert(cue(89.9).lifting == false && cue(90).counter == "50 / 50 次" && cue(90).lifting == nil)
        print("PASS · 90s routine, 50 lift and release times, pet cycles, transitions, recap and timer deadlines")
    }

    static func checkPelvicUpgrade(store: UserDefaults, at start: Date) {
        let key = "deskBuddy.settings.v1"
        var old = Reminders.Preferences()
        old.day = start
        old.idlePercent = 25
        old.completed[.exercise] = 5
        old.exercises = [Activity(.pelvic, name: "夹臀放松", duration: 30),
                         Activity(.pelvic, name: "我的练习", tip: "放松", duration: 20)]
        old.plan = [Selection(id: "move.夹臀放松", minutes: 35),
                    Selection(id: "move.工位提肛", minutes: 20, enabled: false)]
        old.counts = ["move.夹臀放松": 2, "move.工位提肛": 3]
        let json = String(decoding: try! JSONEncoder().encode(old), as: UTF8.self)
        store.set(Data(json.replacingOccurrences(of: "提肛训练", with: "夹臀放松").utf8), forKey: key)
        let p = Activity(.pelvic)
        let m = Reminders(store: store, at: start)
        assert(Activity.defaults.count == 20 && Activity.defaults.contains(p))
        assert(m.exercises.first == p && m.catalogue.count == 2 && m.exercises.last?.duration == 20)
        assert(m.idlePercent == 25 && m.slots == [.action(p), .water, .stand])
        assert(m.minutes(.action(p)) == 20 && !m.enabled(.action(p)) && m.prefs.counts == [p.id: 5])
        let click = start.addingTimeInterval(0.75)
        m.start(p, preparingAt: click)
        assert(m.pose == .yawn && m.active?.start == click.addingTimeInterval(3))
        m.tick(click.addingTimeInterval(61))
        assert(m.active?.left(m.now) == 32)
        m.tick(click.addingTimeInterval(93))
        assert(m.active?.left(m.now) == 0 && m.prefs.completed[.exercise] == 5)
        m.finish(.done)
        let saved = Reminders(store: store, at: start)
        assert(saved.prefs.counts == [p.id: 6] && saved.prefs.completed[.exercise] == 6)
        assert(saved.slots == m.slots && saved.exercises == m.exercises)
        old.exercises?[0] = Activity(.pelvic, duration: 58)
        old.plan = [Selection(id: p.id, minutes: 45)]
        store.set(try! JSONEncoder().encode(old), forKey: key)
        let upgraded = Reminders(store: store, at: start)
        assert(upgraded.exercises.first == p && upgraded.minutes(.action(p)) == 45)
        assert(upgraded.exercises.last?.duration == 20 && upgraded.removed.contains(p) == false)
        print("PASS · merged reminders, disabled state, custom duration, daily counts and saved plan")
    }

    static func checkPetLayout() {
        let visible = CGRect(x: -1440, y: 25, width: 1440, height: 855)
        let card = CGSize(width: 316, height: 226)
        assert(PetLayout.side(at: 50) == 74 && PetLayout.side(at: 100) == 148)
        for anchor in [CGPoint(x: -19, y: 843), CGPoint(x: -1421, y: 25), CGPoint(x: -500, y: 240)] {
            for percent in stride(from: 25, through: 100, by: 5) {
                let side = PetLayout.side(at: percent)
                let layout = PetLayout(anchor: anchor, side: side, card: card, visible: visible)
                let pet = CGRect(origin: layout.pet, size: CGSize(width: side, height: side))
                let bubble = CGRect(origin: layout.bubble, size: card)
                assert(visible.contains(pet) && visible.contains(bubble))
                assert(pet.intersection(bubble).isEmpty)
                if percent == 25 || anchor.x == -500 { assert(PetLayout.anchor(of: pet) == anchor) }
            }
        }
        print("PASS · 16 scales, corner placement, external display, reminder card bounds")
    }

    static func checkCustomization(store: UserDefaults, at date: Date) {
        // The v1.3 payload has neither an exercise list nor an idle percentage.
        var old = Reminders.Preferences()
        old.hideIdle = true
        old.day = date
        old.completed[.water] = 2
        old.index = 1
        store.set(try! JSONEncoder().encode(old), forKey: "deskBuddy.settings.v1")
        let m = Reminders(store: store, at: date)
        assert(m.petPercent == 50 && m.prefs.completed[.water] == 2)
        let tick = m.nextTick(panelVisible: false)
        m.setIdlePercent(25)
        m.setIdlePercent(0)
        assert(m.petPercent == 25 && m.nextTick(panelVisible: false) == tick)
        m.hideIdle(true)
        assert(!m.showPet && Reminders(store: store, at: date).prefs.hideIdle)
        m.hideIdle(false)
        m.tick(tick)
        assert(m.pose == .yawn && m.petPercent == 100)
        m.tick(m.nextDate!)
        assert(m.petPercent == 100 && m.active?.activity.animation == .shrug)
        m.finish(.done)
        assert(m.petPercent == 100)
        m.tick(m.now.addingTimeInterval(3))
        assert(m.petPercent == 25)
        m.removeExercise(Activity(.reach))
        assert(m.planned(.exercise)?.animation == .knees)
        assert(!m.addExercise(.reach, name: "  ", tip: "", duration: 30))
        assert(!m.addExercise(.reach, name: "伸个懒腰", tip: "", duration: 30))
        assert(!m.addExercise(.drink, name: "测试", tip: "", duration: 30))
        assert(!m.addExercise(.march, name: "测试", tip: "", duration: 0))
        assert(m.addExercise(.march, name: " 轻踏步 ", tip: "跟着节奏", duration: 45))
        assert(!m.addExercise(.march, name: "轻踏步", tip: "", duration: 30))
        let custom = m.exercises.first!
        assert(custom.name == "轻踏步" && m.planned(.exercise)?.animation == .knees)
        let saved = Reminders(store: store, at: date)
        assert(saved.exercises == m.exercises && saved.petPercent == 25)
        assert(saved.removed == [Activity(.reach)] && saved.prefs.completed[.exercise] == 1)
        for item in saved.exercises where item.builtIn { saved.removeExercise(item) }
        assert(saved.planned(.exercise) == custom)
        saved.tick(saved.nextDate!)
        assert(saved.active?.activity.name == "轻踏步" && saved.pose.move == .march)
        assert(saved.active?.left(saved.now) == 45 && saved.active?.activity.tip == "跟着节奏")
        saved.finish(.later)
        saved.removeExercise(custom)
        assert(saved.planned(.exercise) == nil && saved.next == .water)
        assert(Reminders(store: store, at: date).exercises.isEmpty)
        saved.restoreExercise(Activity(.reach))
        saved.restoreExercise(Activity(.reach))
        assert(saved.exercises == [Activity(.reach)])
        saved.set(.water, enabled: false)
        saved.set(.stand, enabled: false)
        assert(saved.nextDate == saved.now.addingTimeInterval(45 * 60))
        saved.start(Activity(.reach))
        saved.removeExercise(Activity(.reach))
        assert(saved.active == nil && saved.next == nil)
        assert(saved.addExercise(.shrug, name: "肩膀", tip: "", duration: 5))
        assert(saved.next == .exercise && saved.planned(.exercise)?.tip == Move.shrug.tip)
        print("PASS · v1.3 migration, mini pet, add/delete/restore, rotation, empty library, active & snoozed deletion")
    }
}
