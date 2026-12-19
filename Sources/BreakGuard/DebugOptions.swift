import BreakGuardCore
import Foundation

/// Shortcuts for trying the app quickly. Compiled out of release builds, so
/// they cannot be used to get around a break.
enum DebugOptions {
    #if DEBUG
    private static let env = ProcessInfo.processInfo.environment

    static var dataDirectory: URL? { env["BREAKGUARD_DATA_DIR"].map { URL(fileURLWithPath: $0) } }

    /// BREAKGUARD_TIME_SCALE=30 makes a 30-minute interval last one minute.
    static let scale = env["BREAKGUARD_TIME_SCALE"].flatMap(Double.init) ?? 1

    static func reading() -> ClockReading {
        var r = ClockReading.system()
        r.continuous *= scale
        r.awake *= scale
        return r
    }
    #else
    static let dataDirectory: URL? = nil
    static let scale = 1.0
    static func reading() -> ClockReading { .system() }
    #endif

}
