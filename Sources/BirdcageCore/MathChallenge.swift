import Foundation

public struct MathChallenge: Equatable, Sendable {
    public let prompt: String
    public let answer: Int

    public init(prompt: String, answer: Int) {
        self.prompt = prompt
        self.answer = answer
    }

    public func isCorrect(_ rawInput: String) -> Bool {
        let trimmed = rawInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let value = Int(trimmed) else { return false }
        return value == answer
    }

    public static func generate(using rng: inout some RandomNumberGenerator) -> MathChallenge {
        let kind = Int.random(in: 0...2, using: &rng)
        switch kind {
        case 0:
            // Two-digit times single-digit minus/plus two-digit
            let a = Int.random(in: 23...68, using: &rng)
            let b = Int.random(in: 4...9, using: &rng)
            let c = Int.random(in: 14...49, using: &rng)
            let subtract = Bool.random(using: &rng)
            if subtract {
                return MathChallenge(prompt: "\(a) × \(b) − \(c)", answer: a * b - c)
            } else {
                return MathChallenge(prompt: "\(a) × \(b) + \(c)", answer: a * b + c)
            }
        case 1:
            // Teens multiplication
            let a = Int.random(in: 13...24, using: &rng)
            let b = Int.random(in: 12...19, using: &rng)
            return MathChallenge(prompt: "\(a) × \(b)", answer: a * b)
        default:
            // Three-term mental arithmetic
            let a = Int.random(in: 145...389, using: &rng)
            let b = Int.random(in: 47...138, using: &rng)
            let c = Int.random(in: 29...94, using: &rng)
            return MathChallenge(prompt: "\(a) − \(b) + \(c)", answer: a - b + c)
        }
    }

    public static func generate() -> MathChallenge {
        var rng = SystemRandomNumberGenerator()
        return generate(using: &rng)
    }
}
