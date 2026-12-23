import Foundation

/// How many work intervals ("pomodoros") finished on each calendar day.
/// Kept forever, so it only ever grows.
public struct PomodoroHistory: Codable, Equatable {
    public struct DayCount: Equatable {
        public let day: String
        public let count: Int
    }

    private var days: [String: Int] = [:]

    public init() {}

    public var total: Int { days.values.reduce(0, +) }

    /// One entry per day that has at least one completion, oldest first.
    /// `day` is `"yyyy-MM-dd"` in the calendar passed to `record`/`count`.
    public var sortedDays: [DayCount] {
        days.sorted { $0.key < $1.key }.map { DayCount(day: $0.key, count: $0.value) }
    }

    public func count(on date: Date, calendar: Calendar = .current) -> Int {
        days[Self.key(for: date, calendar: calendar)] ?? 0
    }

    mutating func record(_ count: Int, on date: Date, calendar: Calendar = .current) {
        guard count > 0 else { return }
        days[Self.key(for: date, calendar: calendar), default: 0] += count
    }

    private static func key(for date: Date, calendar: Calendar) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 1970, c.month ?? 1, c.day ?? 1)
    }
}
