import Foundation
import Testing
@testable import BreakGuardCore

/// A Mac whose clocks the tests control.
struct FakeMac {
    var continuous = 1000.0, awake = 1000.0
    var wall: Date
    var boot = 1
    var bootTime: Date

    init(hour: Int = 9) {
        wall = Calendar.current.date(from: DateComponents(year: 2026, month: 3, day: 10, hour: hour))!
        bootTime = wall - 1000
    }
    var reading: ClockReading {
        ClockReading(continuous: continuous, awake: awake, wall: wall, bootTime: bootTime, bootID: "\(boot)")
    }
    mutating func run(_ s: Double) { continuous += s; awake += s; wall += s }
    mutating func sleep(_ s: Double) { continuous += s; wall += s }
    mutating func reboot(off: Double) {
        wall += off; bootTime = wall; boot += 1; continuous = 0; awake = 0
    }
}

struct Rig {
    var mac: FakeMac
    var session: Session
    init(hour: Int = 9, settings: BreakSettings = BreakSettings()) {
        mac = FakeMac(hour: hour)
        session = Session(reading: mac.reading, settings: settings)
        session.launch(mac.reading)
    }
    var engine: CycleEngine { session.engine }
    mutating func run(_ s: Double, away: Bool = false) { mac.run(s); session.tick(mac.reading, away: away) }
    mutating func sleep(_ s: Double) { mac.sleep(s); session.tick(mac.reading, away: false) }
    mutating func relaunch() throws {
        session = try JSONDecoder().decode(Session.self, from: JSONEncoder().encode(session))
        session.launch(mac.reading)
    }
}

let min = 60.0

@Suite struct CycleTests {
    @Test func prdTimeline() {
        var r = Rig()
        #expect(r.engine.phase == .working && r.engine.remaining == 30 * min)
        r.run(28 * min)
        #expect(r.engine.dimLevel == 0 && !r.engine.isEnforcing)
        r.run(1 * min)
        #expect(abs(r.engine.dimLevel - 0.5) < 1e-9 && r.engine.isEnforcing)
        r.run(59)
        #expect(r.engine.dimLevel > 0.99 && r.engine.phase == .working)
        r.run(1)
        #expect(r.engine.phase == .onBreak && r.engine.dimLevel == 1 && r.engine.remaining == 5 * min)
        r.run(5 * min - 1)
        #expect(r.engine.phase == .onBreak)
        r.run(1)
        #expect(r.engine.phase == .working && r.engine.remaining == 30 * min && r.engine.dimLevel == 0)
    }

    @Test func dimmingIsMonotonic() {
        var r = Rig(); r.run(28 * min)
        var last = 0.0
        for _ in 0..<1199 { r.run(0.1); #expect(r.engine.dimLevel >= last); last = r.engine.dimLevel }
    }

    @Test func lateTickDoesNotDrift() {
        var r = Rig(); r.run(31 * min)
        #expect(r.engine.phase == .onBreak && r.engine.remaining == 4 * min)
    }

    @Test func pauseTakesEffectAfterBreak() throws {
        var r = Rig(); r.run(5 * min)
        r.session.setPausePending(true)
        r.run(25 * min); #expect(r.engine.phase == .onBreak)
        r.run(5 * min); #expect(r.engine.phase == .paused)
        r.run(600 * min); #expect(r.engine.phase == .paused)
        try r.relaunch(); #expect(r.engine.phase == .paused)
        r.session.start(); #expect(r.engine.phase == .working && !r.engine.pausePending)
    }

    @Test func pauseCanBeCancelled() {
        var r = Rig()
        r.session.setPausePending(true); r.session.setPausePending(false)
        r.run(35 * min); #expect(r.engine.phase == .working)
    }

    @Test func settingsApplyNextCycle() {
        var r = Rig(); r.run(29 * min)
        var s = BreakSettings(); s.workDuration = 60 * min; s.breakDuration = 10 * min
        r.session.update(settings: s)
        r.run(1 * min); #expect(r.engine.phase == .onBreak && r.engine.remaining == 5 * min)
        r.run(5 * min); #expect(r.engine.remaining == 60 * min && r.engine.plan.rest == 10 * min)
    }

    @Test func settingsAreClamped() {
        var s = BreakSettings(); s.workDuration = 1; s.breakDuration = 1e9; s.dimDuration = 1e9; s.resetMinute = -4
        let c = s.sanitized()
        #expect(c.workDuration == 300 && c.breakDuration == 3600 && c.dimDuration == 150 && c.resetMinute == 0)
    }
}

@Suite struct AbsenceTests {
    @Test func shortSleepFreezesWork() {
        var r = Rig(); r.run(10 * min); r.sleep(4 * min)
        #expect(r.engine.remaining == 20 * min)
        r.sleep(4 * min) // separate naps do not add up
        #expect(r.engine.remaining == 20 * min)
    }
    @Test func longSleepStartsFresh() {
        var r = Rig(); r.run(10 * min); r.sleep(5 * min)
        #expect(r.engine.phase == .working && r.engine.remaining == 30 * min)
    }
    @Test func wakingNearTheEndOfWorkDoesNotStartABreak() {
        var r = Rig(); r.run(30 * min - 0.5)
        r.mac.sleep(60 * min); r.run(1)
        #expect(r.engine.phase == .working && r.engine.remaining == 30 * min - 1)
    }
    @Test func lockFreezesThenCounts() {
        var r = Rig(); r.run(10 * min)
        for _ in 0..<240 { r.run(1, away: true) }
        #expect(r.engine.remaining == 20 * min)
        for _ in 0..<60 { r.run(1, away: true) }
        r.run(0); #expect(r.engine.remaining == 30 * min)
    }
    @Test func longAbsenceCompletesPausingCycle() {
        var r = Rig(); r.session.setPausePending(true); r.sleep(60 * min)
        #expect(r.engine.phase == .paused)
    }
    @Test func sleepDuringBreakCountsAsRest() {
        var r = Rig(); r.run(31 * min); r.sleep(2 * min)
        #expect(r.engine.phase == .onBreak && r.engine.remaining == 2 * min)
        r.sleep(60 * min)
        #expect(r.engine.phase == .working && r.engine.remaining == 30 * min)
    }
}

@Suite struct RestartTests {
    @Test func midWorkAndMidBreak() throws {
        var r = Rig(); r.run(10 * min)
        r.mac.run(60 * min); try r.relaunch()
        #expect(r.engine.phase == .working && r.engine.remaining == 20 * min)
        r.run(21 * min)
        r.mac.run(60 * min); try r.relaunch() // closed app is not rest
        #expect(r.engine.phase == .onBreak && r.engine.remaining == 4 * min)
    }
    @Test func reboot() throws {
        var r = Rig(); r.run(10 * min)
        r.mac.reboot(off: 1 * min); r.mac.run(60 * min); try r.relaunch()
        #expect(r.engine.remaining == 20 * min)
        r.mac.reboot(off: 600 * min); try r.relaunch()
        #expect(r.engine.phase == .working && r.engine.remaining == 30 * min)
    }
    @Test func autoStartOff() throws {
        var s = BreakSettings(); s.autoStart = false
        var r = Rig(settings: s)
        #expect(r.engine.phase == .idle)
        r.session.start(); r.run(10 * min); try r.relaunch()
        #expect(r.engine.remaining == 20 * min)
        r.mac.reboot(off: 600 * min); try r.relaunch()
        #expect(r.engine.phase == .idle)
    }
    @Test func storeRoundTripAndCorruption() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let store = StateStore(directory: dir)
        #expect(store.load() == nil)
        var r = Rig(); r.run(10 * min)
        try store.save(r.session)
        #expect(store.load()?.engine.remaining == 20 * min)
        try Data("{nope".utf8).write(to: store.url)
        #expect(store.load() == nil)
        #expect(FileManager.default.fileExists(atPath: dir.appendingPathComponent("state.unreadable.json").path))
    }
}

@Suite struct EscapeTests {
    /// Runs until the next break begins.
    func toBreak(_ r: inout Rig) { while r.engine.phase != .onBreak { r.run(r.engine.remaining + 0.001) } }

    @Test func onePerHalfNoCarryOver() {
        var r = Rig(hour: 9)
        #expect(r.session.escapesRemaining == 2)
        let escaped1 = r.session.escape(); #expect(!escaped1) // not on a break
        toBreak(&r)
        let escaped2 = r.session.escape(); #expect(escaped2 && r.engine.phase == .working && r.session.escapesRemaining == 1)
        toBreak(&r)
        let escaped3 = r.session.escape(); #expect(!escaped3 && r.engine.phase == .onBreak)
        r.run(3 * 3600); toBreak(&r) // afternoon
        let escaped4 = r.session.escape(); #expect(escaped4 && r.session.escapesRemaining == 0)
        toBreak(&r); let escaped5 = r.session.escape(); #expect(!escaped5)
        r.run(12 * 3600) // next day
        #expect(r.session.escapesRemaining == 2)
    }
    @Test func unusedMorningEscapeIsLost() {
        var r = Rig(hour: 13); #expect(r.session.escapesRemaining == 1)
        toBreak(&r); let escaped6 = r.session.escape(); #expect(escaped6)
        toBreak(&r); let escaped7 = r.session.escape(); #expect(!escaped7)
    }
    @Test func escapeHonoursPendingPause() {
        var r = Rig(); toBreak(&r); r.session.setPausePending(true)
        let escaped8 = r.session.escape(); #expect(escaped8 && r.engine.phase == .paused)
    }
    @Test func clockChangesWhileRunningGrantNothing() throws {
        var r = Rig(); toBreak(&r); _ = r.session.escape()
        for jump in [86400.0, -5 * 86400.0] {
            r.mac.wall += jump; r.run(1)
            #expect(r.session.escapesRemaining == 1 && !r.session.escapeAvailable)
            try r.relaunch()
            #expect(r.session.escapesRemaining == 1 && !r.session.escapeAvailable)
        }
    }
    @Test func clockSetBackAcrossRebootGrantsNothing() throws {
        var r = Rig(); toBreak(&r); _ = r.session.escape()
        r.mac.wall -= 2 * 86400; r.mac.reboot(off: 60); try r.relaunch()
        #expect(r.session.escapesRemaining == 0)
        r.run(24 * 3600); #expect(r.session.escapesRemaining == 2)
    }
    @Test func resetTimeChangeWaitsForCurrentDay() {
        var r = Rig(hour: 9); toBreak(&r); _ = r.session.escape()
        var s = BreakSettings(); s.resetMinute = 10 * 60
        r.session.update(settings: s)
        r.run(2 * 3600); #expect(r.session.escapesRemaining == 1)
        r.run(13 * 3600); #expect(r.session.escapesRemaining == 2) // 00:30
        toBreak(&r); let escaped9 = r.session.escape(); #expect(escaped9)
        r.run(10 * 3600); #expect(r.session.escapesRemaining == 1) // 10:00 grants nothing extra
    }
    @Test func customResetSplitsDay() {
        var s = BreakSettings(); s.resetMinute = 6 * 60
        let r = Rig(hour: 17, settings: s)
        #expect(r.session.escapesRemaining == 2) // halves split at 18:00
        #expect(Calendar.current.component(.hour, from: r.session.ledger.midpoint) == 18)
    }
}

@Suite struct TextTests {
    let v = AcknowledgementValidator()
    @Test func acceptsRealText() {
        #expect(v.check("I know that skipping breaks wears me down and leads to burnout over time. Today a production problem needs me right now, so I am choosing to skip this one.").isValid)
        #expect(v.check("मुझे पता है कि आराम करना मेरी सेहत के लिए बहुत ज़रूरी है और इसे छोड़ना ठीक नहीं है। लेकिन आज एक बहुत ज़रूरी काम है जिसे अभी पूरा करना होगा, इसलिए मैं यह विराम छोड़ रहा हूँ।").isValid)
    }
    @Test(arguments: [
        "", "a", String(repeating: "a", count: 300), String(repeating: " ", count: 300),
        String(repeating: "skip it. ", count: 40),
        "I know that skipping breaks wears me down and leads to burnout over time and today a production problem needs me right now so I am choosing to skip",
    ]) func rejects(_ text: String) { #expect(!v.check(text).isValid) }
    @Test func suggestionsNeverRepeat() {
        var s = Suggestion.random()
        for _ in 0..<200 { let n = Suggestion.random(after: s); #expect(n.activity != s.activity && n.avoid != s.avoid); s = n }
    }
}
