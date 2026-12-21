import Foundation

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
        assert(scheduled() == start.addingTimeInterval(45*60))
        sleeping.tick(scheduled())
        assert(sleeping.active?.move == .reach && scheduled() == sleeping.now.addingTimeInterval(1))
        sleeping.finish(.later)
        assert(sleeping.pose == .idle && !sleeping.showPet)
        sleeping.tick(scheduled())
        assert(sleeping.pose == .yawn)
        sleeping.tick(scheduled())
        assert(sleeping.active?.move == .reach)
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
        sleeping.start(.shrug)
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
        for kind in Kind.allCases { sleeping.set(kind, enabled: false) }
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
        assert(m.active?.move == .reach)
        m.finish(.later)
        advance(299)
        assert(m.active == nil)
        advance(1)
        assert(m.active?.move == .reach)
        m.finish(.done)
        assert(m.prefs.completed[.exercise] == 1)
        assert(m.planned(.exercise) == .shrug)
        advance(89)
        assert(m.active == nil)
        advance(1)
        assert(m.active?.move == .drink)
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
        m.start(.turn)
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
        for kind in Kind.allCases { m.set(kind, enabled: true); m.set(kind, minutes: 1) }
        var seen = Set<Kind>()
        for _ in 0..<240 {
            advance(1)
            if let s = m.active { seen.insert(s.move.kind) }
        }
        assert(seen.count == 3)
        now.addTimeInterval(800)
        m.tick(now, wake: true)
        assert(m.active == nil && m.nextDate == now.addingTimeInterval(60))
        for kind in Kind.allCases { m.set(kind, enabled: false) }
        assert(m.next == nil)
        for move in Move.allCases {
            m.start(move)
            assert(m.active?.move == move)
            advance(move.duration)
            assert(m.active == nil && m.next == nil && m.pose == .idle)
        }
        print("PASS · background deadlines, 22 activities, yawn, celebration, intervals, rotation, collisions, completion, pause, snooze, wake, hours, persistence")
    }
}
