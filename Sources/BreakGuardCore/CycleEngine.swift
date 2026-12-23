import Foundation

public enum Phase: String, Codable {
    /// Never started, or waiting for the user to press Start.
    case idle
    case working
    case onBreak
    /// Paused by the user after a completed cycle.
    case paused
}

/// The work/break state machine. It only knows about elapsed time that callers
/// measured, never about clocks, so late ticks cannot make it drift.
public struct CycleEngine: Codable, Equatable {
    /// Durations are captured when a cycle starts, so that changing settings
    /// cannot be used to dodge a break that is about to begin.
    public struct Plan: Codable, Equatable {
        public var work: Double
        public var rest: Double
        public var dim: Double

        public init(_ settings: BreakSettings) {
            let s = settings.sanitized()
            work = s.workDuration
            rest = s.breakDuration
            dim = s.dimDuration
        }
    }

    public private(set) var phase: Phase = .idle
    public private(set) var remaining: Double = 0
    public private(set) var plan: Plan
    public private(set) var pausePending = false
    /// Time spent away (asleep, locked) during the current work interval.
    private var awayTime: Double = 0

    public init(settings: BreakSettings) {
        plan = Plan(settings)
    }

    // MARK: Derived state

    public var isDimming: Bool { phase == .working && remaining < plan.dim }

    /// While true, the app declines an ordinary Quit.
    public var isEnforcing: Bool { phase == .onBreak || isDimming }

    /// 0 = normal screen, 1 = fully black.
    public var dimLevel: Double {
        switch phase {
        case .onBreak: return 1
        case .idle, .paused: return 0
        case .working:
            guard isDimming, plan.dim > 0 else { return 0 }
            let t = (1 - remaining / plan.dim).clamped(to: 0 ... 1)
            return t * t * (3 - 2 * t)
        }
    }

    // MARK: User actions

    public mutating func start(settings: BreakSettings) {
        guard phase == .idle || phase == .paused else { return }
        pausePending = false
        beginWork(settings)
    }

    /// Pausing lets the current cycle, including its break, finish first.
    public mutating func setPausePending(_ pending: Bool) {
        guard phase == .working || phase == .onBreak else { return }
        pausePending = pending
    }

    /// Ends a break early. The caller is responsible for consuming an escape.
    public mutating func escapeBreak(settings: BreakSettings) {
        guard phase == .onBreak else { return }
        finishCycle(settings)
    }

    // MARK: Time

    /// - Parameter away: the user was not at the screen (sleep, lock). Work
    ///   freezes during that time; a break keeps counting down, as it is rest.
    /// - Returns: how many work intervals finished during this call.
    @discardableResult
    public mutating func advance(by elapsed: Double, away: Bool, settings: BreakSettings) -> Int {
        var left = max(0, elapsed)
        var completed = 0
        while left > 0 {
            switch phase {
            case .idle, .paused:
                return completed
            case .working where away:
                awayTime += left
                return completed
            case .working:
                let step = min(left, remaining)
                remaining -= step
                left -= step
                if remaining <= 0 {
                    completed += 1
                    phase = .onBreak
                    remaining = plan.rest
                }
            case .onBreak:
                let step = min(left, remaining)
                remaining -= step
                left -= step
                if remaining <= 0 { finishCycle(settings) }
            }
        }
        return completed
    }

    /// The user is back at the screen. An absence at least as long as a break
    /// counts as one, which completes the current cycle.
    /// - Returns: 1 if a work interval finished this way, else 0.
    @discardableResult
    public mutating func returnFromAway(settings: BreakSettings) -> Int {
        let rested = awayTime >= plan.rest
        awayTime = 0
        guard phase == .working && rested else { return 0 }
        finishCycle(settings)
        return 1
    }

    /// Used at launch after a long shutdown when automatic start is off.
    mutating func becomeIdle() {
        phase = .idle
        remaining = 0
        awayTime = 0
        pausePending = false
    }

    private mutating func finishCycle(_ settings: BreakSettings) {
        if pausePending {
            pausePending = false
            phase = .paused
            remaining = 0
            awayTime = 0
        } else {
            beginWork(settings)
        }
    }

    private mutating func beginWork(_ settings: BreakSettings) {
        plan = Plan(settings)
        phase = .working
        remaining = plan.work
        awayTime = 0
    }

    /// Repairs values read from disk that could not have been produced here.
    func sanitized(settings: BreakSettings) -> CycleEngine {
        var e = self
        var s = settings
        s.workDuration = plan.work
        s.breakDuration = plan.rest
        s.dimDuration = plan.dim
        e.plan = Plan(s)
        switch phase {
        case .idle, .paused: e.remaining = 0
        case .working: e.remaining = remaining.clamped(to: 0.001 ... e.plan.work)
        case .onBreak: e.remaining = remaining.clamped(to: 0.001 ... e.plan.rest)
        }
        e.awayTime = max(0, awayTime)
        return e
    }
}
