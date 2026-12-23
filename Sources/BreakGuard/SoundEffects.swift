import AppKit

/// Short feedback sounds for the work/break cycle, using macOS's built-in
/// system sounds so there is nothing to bundle.
enum SoundEffects {
    enum Event {
        /// A work interval just ended and a break began.
        case focusComplete
        /// A new work interval just began (Start, Continue, or automatically
        /// after a break).
        case restart
    }

    static func play(_ event: Event) {
        let name: NSSound.Name
        switch event {
        case .focusComplete: name = "Glass"
        case .restart: name = "Pop"
        }
        NSSound(named: name)?.play()
    }
}
