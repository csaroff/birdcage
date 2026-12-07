import Foundation

public enum Roasts {
    public static let blockedPageHeadlines: [String] = [
        "NOPE. X IS IN THE CAGE.",
        "STEP AWAY FROM THE SLOP TROUGH.",
        "YOUR AGENT IS WORKING. WHY AREN'T YOU?",
        "CAUGHT CMD-TABBING IN 4K.",
        "NOT TODAY, DOPAMINE GOBLIN.",
    ]

    public static let blockedPageSubtitles: [String] = [
        "The agent is taking 14 whole seconds to run tests. Sit with your thoughts like a normal human.",
        "Nothing on x.com has ever helped you finish a single goal on your list below.",
        "Close the tab. Drink some water. Read a line of code. Literally stare at the ceiling.",
        "You literally built this app to stop yourself from doing the exact thing you just did.",
        "Spoiler alert: everyone on X is still arguing about the same three things from yesterday.",
        "Reflexive Cmd-Tab detected. Your prefrontal cortex has been notified.",
        "Imagine explaining to your future self that you missed your goals to read reply guys.",
    ]

    public static let unblockRoasts: [String] = [
        "Oh, did the agent pause for 12 seconds? Better immediately flood your brain with engagement bait.",
        "You're really clicking 'Unblock' right now? Look at your goals below. Look them in the eye.",
        "Weak. Truly inspiring levels of lack of impulse control.",
        "There is a 99.4% chance that whatever you're about to read on X will make you dumber and slightly angrier.",
        "Ah yes, 'just a quick check' — the three most expensive words in software engineering.",
    ]

    public static let bailoutPraise: [String] = [
        "Good call. Back to shipping.",
        "Dignity preserved. Go crush your goals.",
        "Impulse defeated. The timeline can wait.",
        "Rare W for the prefrontal cortex.",
    ]

    public static let partingShots: [String] = [
        "No timer. Bold. Don't forget to lock the cage again once you remember why you hate that website.",
        "Cage left open. May the hot takes be worth whatever you were supposed to finish today.",
        "Unblocked with no safety net. You'll be back here the moment the slop wears off.",
    ]

    public static func random<T>(from list: [T]) -> T {
        list.randomElement()!
    }
}
