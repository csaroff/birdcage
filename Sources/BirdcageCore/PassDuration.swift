import Foundation

/// The timed passes offered after the Walk of Shame. Every one auto-relocks,
/// so the cage always slams shut on its own.
public enum PassDuration: Int, CaseIterable, Identifiable, Sendable {
    case oneMinute = 1
    case fiveMinutes = 5
    case fifteenMinutes = 15

    public var id: Int { rawValue }

    public var minutes: Int { rawValue }

    public var seconds: TimeInterval { TimeInterval(rawValue * 60) }

    /// Big label on the pass button.
    public var buttonTitle: String { "\(rawValue) min" }

    /// Human phrase for banner text.
    public var phrase: String { Self.phrase(for: seconds) }

    public static func phrase(for seconds: TimeInterval) -> String {
        if seconds >= 60, seconds.truncatingRemainder(dividingBy: 60) == 0 {
            let minutes = Int(seconds / 60)
            return minutes == 1 ? "1 minute" : "\(minutes) minutes"
        }
        let secs = Int(seconds.rounded())
        return secs == 1 ? "1 second" : "\(secs) seconds"
    }
}
