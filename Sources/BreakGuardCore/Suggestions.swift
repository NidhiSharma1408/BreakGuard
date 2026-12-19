import Foundation

public struct Suggestion: Equatable {
    public var activity: String
    public var avoid: String

    public static let activities = [
        "Walk around your room or home.",
        "Stretch your shoulders, neck, and back gently.",
        "Drink a glass of water.",
        "Look outside or at a distant object to rest your eyes.",
        "Stand up and move around.",
        "Take a few slow, deep breaths.",
        "Relax your hands and wrists.",
        "Step outside for some fresh air.",
    ]

    public static let avoidances = [
        "Do not start scrolling through your mobile phone.",
        "Do not switch to another screen.",
        "Do not check social media.",
        "Do not start another computer-based task.",
        "Do not use the break to catch up on other work.",
    ]

    /// A random pair that differs from `previous` in both parts.
    public static func random(after previous: Suggestion? = nil) -> Suggestion {
        Suggestion(
            activity: activities.filter { $0 != previous?.activity }.randomElement()!,
            avoid: avoidances.filter { $0 != previous?.avoid }.randomElement()!
        )
    }
}
