import Foundation

public struct BreakSettings: Codable, Equatable {
    public static let workRange: ClosedRange<Double> = 300 ... 10_800 // 5 to 180 min
    public static let breakRange: ClosedRange<Double> = 60 ... 3600 // 1 to 60 min
    public static let dimRange: ClosedRange<Double> = 30 ... 600 // 0.5 to 10 min

    /// All durations are in seconds.
    public var workDuration: Double = 30 * 60
    public var breakDuration: Double = 5 * 60
    public var dimDuration: Double = 2 * 60
    /// Minutes after midnight at which the escape day resets.
    public var resetMinute: Int = 0
    public var autoStart: Bool = true

    public init() {}

    public var maxDim: Double { min(Self.dimRange.upperBound, workDuration / 2) }

    public func sanitized() -> BreakSettings {
        var s = self
        s.workDuration = workDuration.clamped(to: Self.workRange)
        s.breakDuration = breakDuration.clamped(to: Self.breakRange)
        s.dimDuration = dimDuration.clamped(to: Self.dimRange.lowerBound ... s.maxDim)
        s.resetMinute = min(max(resetMinute, 0), 24 * 60 - 1)
        return s
    }
}

extension Comparable {
    func clamped(to range: ClosedRange<Self>) -> Self {
        min(max(self, range.lowerBound), range.upperBound)
    }
}
