import AppKit
import BreakGuardCore
import os

/// Drives the session from the system clocks and publishes it to the UI.
final class AppModel: ObservableObject {
    @Published private(set) var session: Session
    @Published private(set) var suggestion = Suggestion.random()
    @Published private(set) var saveFailed = false
    /// Kept here rather than in the view so that it survives display changes.
    @Published var escapeOpen = false
    @Published var escapeText = ""

    /// Called after every change to the session.
    var onUpdate: (() -> Void)?
    /// Set by SystemEvents while the screen is locked, asleep or switched away.
    var isAway = false { didSet { if oldValue != isAway { tick(awayDuringTick: oldValue) } } }

    let validator = AcknowledgementValidator()
    private let store: StateStore
    private var timer: Timer?
    private var lastSave = 0.0
    private var activity: NSObjectProtocol?
    private let log = Logger(subsystem: "local.breakguard", category: "state")

    private static let saveInterval = 5.0
    private static let suggestionInterval = 60.0

    var engine: CycleEngine { session.engine }

    init() {
        store = StateStore(directory: DebugOptions.dataDirectory ?? StateStore.defaultDirectory)
        let reading = DebugOptions.reading()
        var loaded = store.load() ?? Session(reading: reading)
        loaded.launch(reading)
        session = loaded
        save()
    }

    func run() {
        // Without this, App Nap could delay the timer while no window is open.
        // It does not keep the Mac or its display awake.
        activity = ProcessInfo.processInfo.beginActivity(
            options: .userInitiatedAllowingIdleSystemSleep, reason: "Work and break timer")
        tick()
    }

    func tick() { tick(awayDuringTick: isAway) }

    private func tick(awayDuringTick away: Bool) {
        mutate { $0.tick(DebugOptions.reading(), away: away) }
        if session.clock.last.continuous - lastSave >= Self.saveInterval { save() }
        scheduleNextTick()
    }

    private func scheduleNextTick() {
        let interval: Double
        if engine.isDimming && !isAway {
            interval = 1.0 / 30 // smooth steps
        } else {
            // Wake just after the displayed second changes, and not more often.
            let fraction = engine.remaining.truncatingRemainder(dividingBy: 1)
            interval = ((fraction < 0.02 ? fraction + 1 : fraction) + 0.005) / DebugOptions.scale
        }
        timer?.invalidate()
        let t = Timer(timeInterval: interval, repeats: false) { [weak self] _ in self?.tick() }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    // MARK: Actions

    func start() { mutate { $0.start() } }
    func setPausePending(_ pending: Bool) { mutate { $0.setPausePending(pending) } }
    func update(_ settings: BreakSettings) {
        mutate { $0.update(settings: settings) }
        save()
    }

    func confirmEscape() {
        guard validator.check(escapeText).isValid else { return }
        mutate { _ = $0.escape() }
    }

    /// Applies a change, then persists and reacts if the cycle moved on.
    private func mutate(_ change: (inout Session) -> Void) {
        let before = session
        change(&session)
        let old = before.engine, new = engine

        if new.phase != old.phase {
            escapeOpen = false
            escapeText = ""
            if new.phase == .onBreak { suggestion = .random(after: suggestion) }
            if old.phase == .working && new.phase == .onBreak { SoundEffects.play(.focusComplete) }
            if new.phase == .working && old.phase != .working { SoundEffects.play(.restart) }
        } else if new.phase == .onBreak {
            let slot = { (e: CycleEngine) in Int((e.plan.rest - e.remaining) / Self.suggestionInterval) }
            if slot(new) != slot(old) { suggestion = .random(after: suggestion) }
        }
        if new.phase != old.phase || new.pausePending != old.pausePending || before.ledger != session.ledger {
            save()
        }
        onUpdate?()
    }

    func save() {
        lastSave = session.clock.last.continuous
        do {
            try store.save(session)
            if saveFailed { saveFailed = false }
        } catch {
            log.error("Could not save state: \(error.localizedDescription, privacy: .public)")
            if !saveFailed { saveFailed = true }
        }
    }
}

// MARK: Text shared by the views

extension AppModel {
    var countdown: String { Self.clock(engine.remaining) }

    static func clock(_ seconds: Double) -> String {
        let s = Int(seconds.rounded(.up))
        return s >= 3600 ? String(format: "%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60)
                         : String(format: "%02d:%02d", s / 60, s % 60)
    }

    static func duration(_ seconds: Double) -> String {
        let f = DateComponentsFormatter()
        f.unitsStyle = .full
        f.allowedUnits = [.hour, .minute, .second]
        return f.string(from: seconds.rounded()) ?? ""
    }

    var escapeSummary: String {
        let n = session.escapesRemaining
        return "\(n) of \(EscapeLedger.perDay) emergency escapes left today"
    }

    var completedToday: Int { session.history.count(on: session.clock.now) }

    var completedSummary: String {
        let n = completedToday
        return n == 1 ? "1 focus session completed today" : "\(n) focus sessions completed today"
    }

    private static let historyDayFormat: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.locale = Locale(identifier: "en_US_POSIX")
        return f
    }()

    private static let historyDisplayFormat: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .medium
        return f
    }()

    /// A history day key ("yyyy-MM-dd") as a readable date, most recent first
    /// when used to sort `session.history.sortedDays.reversed()`.
    static func displayDay(_ key: String) -> String {
        guard let date = historyDayFormat.date(from: key) else { return key }
        return historyDisplayFormat.string(from: date)
    }

    /// When the next escape becomes usable, for when none is right now.
    var nextEscape: String {
        let ledger = session.ledger
        let next = ledger.isFirstHalf(session.clock.now) ? ledger.midpoint : ledger.end
        return next.formatted(date: .omitted, time: .shortened)
    }
}
