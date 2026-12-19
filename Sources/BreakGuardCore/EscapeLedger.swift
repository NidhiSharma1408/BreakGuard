import Foundation

/// Two emergency escapes per escape day: one for each half. Unused escapes
/// never carry over.
public struct EscapeLedger: Codable, Equatable {
    public private(set) var start: Date
    public private(set) var end: Date
    public private(set) var usedFirst = false
    public private(set) var usedSecond = false

    public static let perDay = 2
    /// Shortest allowed escape day, so that moving the reset time cannot be
    /// used to collect extra escapes. Leaves room for daylight saving changes.
    private static let minimumDay: Double = 18 * 3600

    public init(now: Date, resetMinute: Int, calendar: Calendar = .current) {
        start = Self.lastReset(before: now, resetMinute, calendar)
        end = Self.nextReset(after: start, resetMinute, calendar)
    }

    public var midpoint: Date { start + end.timeIntervalSince(start) / 2 }

    public func isFirstHalf(_ now: Date) -> Bool { now < midpoint }

    public func isAvailable(at now: Date) -> Bool {
        isFirstHalf(now) ? !usedFirst : !usedSecond
    }

    /// Escapes that can still be used before the next reset.
    public func remaining(at now: Date) -> Int {
        (isFirstHalf(now) && !usedFirst ? 1 : 0) + (usedSecond ? 0 : 1)
    }

    public mutating func consume(at now: Date) -> Bool {
        guard isAvailable(at: now) else { return false }
        if isFirstHalf(now) { usedFirst = true } else { usedSecond = true }
        return true
    }

    public mutating func update(now: Date, resetMinute: Int, calendar: Calendar = .current) {
        if now >= end {
            let newStart = max(end, Self.lastReset(before: now, resetMinute, calendar))
            start = newStart
            end = Self.nextReset(after: newStart, resetMinute, calendar)
            usedFirst = false
            usedSecond = false
        } else if now < start {
            // The clock was set back across a reboot. Grant nothing until the
            // next reset, so going back in time never restores an escape.
            self = EscapeLedger(now: now, resetMinute: resetMinute, calendar: calendar)
            usedFirst = true
            usedSecond = true
        }
    }

    private static func time(_ minute: Int) -> DateComponents {
        DateComponents(hour: minute / 60, minute: minute % 60, second: 0)
    }

    private static func lastReset(before now: Date, _ minute: Int, _ calendar: Calendar) -> Date {
        // Search from just after `now` so that an exact match is included.
        calendar.nextDate(after: now + 0.001, matching: time(minute), matchingPolicy: .nextTime,
                          direction: .backward) ?? calendar.startOfDay(for: now)
    }

    private static func nextReset(after start: Date, _ minute: Int, _ calendar: Calendar) -> Date {
        calendar.nextDate(after: start + minimumDay - 1, matching: time(minute),
                          matchingPolicy: .nextTime) ?? start + 24 * 3600
    }
}
