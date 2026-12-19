import Foundation

/// Everything that is persisted, and the rules that tie the parts together.
public struct Session: Codable, Equatable {
    public private(set) var settings: BreakSettings
    public private(set) var engine: CycleEngine
    public private(set) var ledger: EscapeLedger
    public private(set) var clock: TrustedClock

    public init(reading: ClockReading, settings: BreakSettings = BreakSettings()) {
        self.settings = settings.sanitized()
        clock = TrustedClock(reading)
        engine = CycleEngine(settings: settings)
        ledger = EscapeLedger(now: reading.wall, resetMinute: settings.resetMinute)
    }

    public var escapesRemaining: Int { ledger.remaining(at: clock.now) }
    public var escapeAvailable: Bool { ledger.isAvailable(at: clock.now) }

    public mutating func tick(_ reading: ClockReading, away: Bool) {
        let elapsed = clock.advance(to: reading)
        engine.advance(by: elapsed.asleep, away: true, settings: settings)
        // Credit the absence before counting new work, or an interval that was
        // nearly over would start a break the moment the user comes back.
        if !away { engine.returnFromAway(settings: settings) }
        engine.advance(by: elapsed.awake, away: away, settings: settings)
        ledger.update(now: clock.now, resetMinute: settings.resetMinute)
    }

    /// Call once after loading from disk (or creating) a session at launch.
    public mutating func launch(_ reading: ClockReading) {
        settings = settings.sanitized()
        engine = engine.sanitized(settings: settings)

        // While BreakGuard was not running, only time asleep or switched off
        // counts as absence. The user may have been working the rest of it.
        let elapsed = clock.advance(to: reading)
        ledger.update(now: clock.now, resetMinute: settings.resetMinute)
        let wasWorking = engine.phase == .working
        let rested = elapsed.asleep >= engine.plan.rest
        engine.advance(by: elapsed.asleep, away: true, settings: settings)
        engine.returnFromAway(settings: settings)

        if wasWorking && rested && !settings.autoStart && engine.phase == .working {
            engine.becomeIdle()
        }
        if engine.phase == .idle && settings.autoStart {
            engine.start(settings: settings)
        }
    }

    public mutating func update(settings new: BreakSettings) { settings = new.sanitized() }
    public mutating func start() { engine.start(settings: settings) }
    public mutating func setPausePending(_ pending: Bool) { engine.setPausePending(pending) }

    /// Consumes an escape and ends the break. Returns false, changing nothing,
    /// if there is no break or no escape available.
    public mutating func escape() -> Bool {
        guard engine.phase == .onBreak, ledger.consume(at: clock.now) else { return false }
        engine.escapeBreak(settings: settings)
        return true
    }
}
