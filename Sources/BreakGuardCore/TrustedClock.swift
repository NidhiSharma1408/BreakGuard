import Foundation

/// One simultaneous reading of every clock we use.
public struct ClockReading: Codable, Equatable {
    /// Seconds since boot, including time asleep. Unaffected by clock changes.
    public var continuous: Double
    /// Seconds since boot, excluding time asleep.
    public var awake: Double
    public var wall: Date
    public var bootTime: Date
    public var bootID: String

    public init(continuous: Double, awake: Double, wall: Date, bootTime: Date, bootID: String) {
        self.continuous = continuous
        self.awake = awake
        self.wall = wall
        self.bootTime = bootTime
        self.bootID = bootID
    }

    public static func system() -> ClockReading {
        var boot = timeval()
        var size = MemoryLayout<timeval>.size
        sysctlbyname("kern.boottime", &boot, &size, nil, 0)

        var buffer = [CChar](repeating: 0, count: 64)
        var length = buffer.count
        sysctlbyname("kern.bootsessionuuid", &buffer, &length, nil, 0)

        return ClockReading(
            continuous: Double(clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW)) / 1e9,
            awake: Double(clock_gettime_nsec_np(CLOCK_UPTIME_RAW)) / 1e9,
            wall: Date(),
            bootTime: Date(timeIntervalSince1970: Double(boot.tv_sec)),
            bootID: String(cString: buffer)
        )
    }
}

/// A calendar clock that ignores changes to the system time while the Mac is
/// running. After a reboot the system time is the only offline source left.
public struct TrustedClock: Codable, Equatable {
    public private(set) var last: ClockReading
    public private(set) var now: Date

    public init(_ reading: ClockReading) {
        last = reading
        now = reading.wall
    }

    public struct Elapsed: Equatable {
        public var awake: Double
        public var asleep: Double
    }

    /// Moves to `reading` and reports how much time passed since the last one.
    public mutating func advance(to reading: ClockReading) -> Elapsed {
        defer { last = reading }
        if reading.bootID == last.bootID {
            let total = max(0, reading.continuous - last.continuous)
            let awake = (reading.awake - last.awake).clamped(to: 0 ... total)
            now += total
            // The two clocks are read microseconds apart; ignore that noise.
            let asleep = total - awake
            return asleep < 0.01 ? Elapsed(awake: total, asleep: 0) : Elapsed(awake: awake, asleep: asleep)
        }
        // Rebooted: time between the last reading and boot was spent switched
        // off. Time after boot is not rest, the user may have been working.
        let off = max(0, reading.bootTime.timeIntervalSince(now))
        now = reading.wall
        return Elapsed(awake: 0, asleep: off)
    }
}
