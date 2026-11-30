import Foundation

public struct DailyGoal: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public var text: String
    public var done: Bool
    public let createdAt: Date

    public init(id: UUID = UUID(), text: String, done: Bool = false, createdAt: Date = Date()) {
        self.id = id
        self.text = text
        self.done = done
        self.createdAt = createdAt
    }
}

public struct DailyStats: Codable, Equatable, Sendable {
    public var peeksBlocked: Int
    public var unblockAttemptsStarted: Int
    public var unblockAttemptsAbandoned: Int
    public var unblocksCompleted: Int
    public var totalBlockedSeconds: TimeInterval

    public init(
        peeksBlocked: Int = 0,
        unblockAttemptsStarted: Int = 0,
        unblockAttemptsAbandoned: Int = 0,
        unblocksCompleted: Int = 0,
        totalBlockedSeconds: TimeInterval = 0
    ) {
        self.peeksBlocked = peeksBlocked
        self.unblockAttemptsStarted = unblockAttemptsStarted
        self.unblockAttemptsAbandoned = unblockAttemptsAbandoned
        self.unblocksCompleted = unblocksCompleted
        self.totalBlockedSeconds = totalBlockedSeconds
    }
}

public struct PersistedState: Codable, Equatable, Sendable {
    public var goals: [DailyGoal]
    public var blockedSince: Date?
    public var relockAt: Date?
    public var dailyStats: [String: DailyStats]

    public init(
        goals: [DailyGoal] = [],
        blockedSince: Date? = nil,
        relockAt: Date? = nil,
        dailyStats: [String: DailyStats] = [:]
    ) {
        self.goals = goals
        self.blockedSince = blockedSince
        self.relockAt = relockAt
        self.dailyStats = dailyStats
    }
}

public struct StateSnapshot: Sendable {
    public let goals: [DailyGoal]
    public let stats: DailyStats
    public let blockedSince: Date?
    public let isBlocked: Bool

    public init(goals: [DailyGoal], stats: DailyStats, blockedSince: Date?, isBlocked: Bool) {
        self.goals = goals
        self.stats = stats
        self.blockedSince = blockedSince
        self.isBlocked = isBlocked
    }

    public func currentFocusSeconds(now: Date = Date()) -> TimeInterval {
        var total = stats.totalBlockedSeconds
        if isBlocked, let since = blockedSince {
            total += max(0, now.timeIntervalSince(since))
        }
        return total
    }
}

public enum DurationFormatter {
    public static func short(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds))
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let secs = total % 60
        if hours > 0 {
            return "\(hours)h \(minutes)m"
        }
        if minutes > 0 {
            return "\(minutes)m \(secs)s"
        }
        return "\(secs)s"
    }

    public static func countdown(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(ceil(seconds)))
        let minutes = total / 60
        let secs = total % 60
        return String(format: "%d:%02d", minutes, secs)
    }
}

public final class StateStore: ObservableObject {
    @Published public private(set) var state: PersistedState
    private let fileURL: URL
    private let calendar: Calendar

    public static var defaultFileURL: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        return appSupport.appendingPathComponent("Birdcage", isDirectory: true).appendingPathComponent("state.json")
    }

    public init(fileURL: URL = StateStore.defaultFileURL, calendar: Calendar = .current) {
        self.fileURL = fileURL
        self.calendar = calendar
        self.state = Self.load(from: fileURL) ?? PersistedState()
    }

    public func todayKey(for date: Date = Date()) -> String {
        let comps = calendar.dateComponents([.year, .month, .day], from: date)
        let y = comps.year ?? 2026
        let m = comps.month ?? 1
        let d = comps.day ?? 1
        return String(format: "%04d-%02d-%02d", y, m, d)
    }

    public var todayStats: DailyStats {
        state.dailyStats[todayKey()] ?? DailyStats()
    }

    public var unfinishedGoals: [DailyGoal] {
        state.goals.filter { !$0.done }
    }

    public func snapshot(isBlocked: Bool) -> StateSnapshot {
        StateSnapshot(
            goals: state.goals,
            stats: todayStats,
            blockedSince: state.blockedSince,
            isBlocked: isBlocked
        )
    }

    public func addGoal(_ rawText: String) {
        let trimmed = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        state.goals.append(DailyGoal(text: trimmed))
        save()
    }

    public func toggleGoal(id: UUID) {
        guard let idx = state.goals.firstIndex(where: { $0.id == id }) else { return }
        state.goals[idx].done.toggle()
        save()
    }

    public func deleteGoal(id: UUID) {
        state.goals.removeAll { $0.id == id }
        save()
    }

    public func clearCompletedGoals() {
        state.goals.removeAll { $0.done }
        save()
    }

    public func recordBlockStarted(at date: Date = Date()) {
        if state.blockedSince == nil {
            state.blockedSince = date
        }
        state.relockAt = nil
        save()
    }

    public func recordUnblockCompleted(relockAfter: TimeInterval?, at date: Date = Date()) {
        let key = todayKey(for: date)
        var stats = state.dailyStats[key] ?? DailyStats()
        if let since = state.blockedSince {
            stats.totalBlockedSeconds += max(0, date.timeIntervalSince(since))
        }
        stats.unblocksCompleted += 1
        state.dailyStats[key] = stats
        state.blockedSince = nil
        state.relockAt = relockAfter.map { date.addingTimeInterval($0) }
        save()
    }

    public func clearRelockTimer() {
        guard state.relockAt != nil else { return }
        state.relockAt = nil
        save()
    }

    public func recordPeekBlocked(count: Int = 1, at date: Date = Date()) {
        guard count > 0 else { return }
        let key = todayKey(for: date)
        var stats = state.dailyStats[key] ?? DailyStats()
        stats.peeksBlocked += count
        state.dailyStats[key] = stats
        save()
    }

    public func recordUnblockAttemptStarted(at date: Date = Date()) {
        let key = todayKey(for: date)
        var stats = state.dailyStats[key] ?? DailyStats()
        stats.unblockAttemptsStarted += 1
        state.dailyStats[key] = stats
        save()
    }

    public func recordUnblockAttemptAbandoned(at date: Date = Date()) {
        let key = todayKey(for: date)
        var stats = state.dailyStats[key] ?? DailyStats()
        stats.unblockAttemptsAbandoned += 1
        state.dailyStats[key] = stats
        save()
    }

    public func currentSessionDuration(now: Date = Date()) -> TimeInterval {
        guard let since = state.blockedSince else { return 0 }
        return max(0, now.timeIntervalSince(since))
    }

    private func save() {
        do {
            let dir = fileURL.deletingLastPathComponent()
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(state)
            try data.write(to: fileURL, options: .atomic)
        } catch {
            // Keep running even if disk write fails.
        }
    }

    private static func load(from url: URL) -> PersistedState? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(PersistedState.self, from: data)
    }
}
