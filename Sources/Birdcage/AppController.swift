import AppKit
import BirdcageCore
import Combine
import Foundation

struct StatusBanner: Equatable {
    enum Kind {
        case info
        case success
        case warning
        case error
    }

    let kind: Kind
    let text: String
}

@MainActor
final class AppController: ObservableObject {
    let store: StateStore
    let hostsBlocker: HostsBlocker
    private let watchdog: BrowserWatchdog
    private var pageServer: BlockedPageServer?
    private var tickTimer: Timer?
    private var cancellables: Set<AnyCancellable> = []

    @Published var isBlocked: Bool = false
    @Published var isHelperInstalled: Bool = false
    @Published var isBusy: Bool = false
    @Published var statusBanner: StatusBanner?
    @Published var automationDeniedBrowsers: [String] = []
    @Published var now: Date = Date()

    var onStatusAppearanceChanged: (() -> Void)?
    var onOpenGauntletRequested: (() -> Void)?

    var blockedPageURL: URL {
        pageServer?.blockedURL ?? URL(string: "http://127.0.0.1:48912/blocked")!
    }

    init(store: StateStore = StateStore(), hostsBlocker: HostsBlocker = HostsBlocker()) {
        self.store = store
        self.hostsBlocker = hostsBlocker
        self.watchdog = BrowserWatchdog()

        self.isBlocked = hostsBlocker.isCurrentlyBlocked()
        self.isHelperInstalled = hostsBlocker.isHelperInstalled()

        store.objectWillChange
            .sink { [weak self] _ in
                self?.objectWillChange.send()
            }
            .store(in: &cancellables)

        startLocalServer()

        if isBlocked {
            store.recordBlockStarted()
            startWatchdog()
        }

        startTickTimer()
    }

    deinit {
        tickTimer?.invalidate()
        watchdog.stop()
        pageServer?.stop()
    }

    var relockRemainingSeconds: TimeInterval? {
        guard !isBlocked, let relockAt = store.state.relockAt else { return nil }
        let rem = relockAt.timeIntervalSince(now)
        return rem > 0 ? rem : 0
    }

    func refreshStatusFromDisk() {
        let blocked = hostsBlocker.isCurrentlyBlocked()
        let helper = hostsBlocker.isHelperInstalled()
        isHelperInstalled = helper
        if blocked != isBlocked {
            isBlocked = blocked
            if blocked {
                store.recordBlockStarted()
                startWatchdog()
            } else {
                watchdog.stop()
            }
            onStatusAppearanceChanged?()
        }
    }

    func blockNow() {
        guard !isBusy else { return }
        isBusy = true
        statusBanner = nil
        let blocker = hostsBlocker

        Task {
            do {
                try await Task.detached(priority: .userInitiated) {
                    try blocker.setBlocked(true)
                }.value
                self.isBlocked = true
                self.isBusy = false
                self.store.recordBlockStarted()
                self.startWatchdog()
                self.statusBanner = StatusBanner(
                    kind: .success,
                    text: "X is in the cage. Go crush your goals."
                )
                self.onStatusAppearanceChanged?()
            } catch {
                self.isBusy = false
                self.statusBanner = StatusBanner(
                    kind: .error,
                    text: error.localizedDescription
                )
            }
        }
    }

    func completeUnblock(relockAfter: TimeInterval?, onFinished: @escaping @MainActor (Result<Void, Error>) -> Void) {
        guard !isBusy else { return }
        isBusy = true
        let blocker = hostsBlocker

        Task {
            do {
                try await Task.detached(priority: .userInitiated) {
                    try blocker.setBlocked(false)
                }.value
                self.isBlocked = false
                self.isBusy = false
                self.watchdog.stop()
                self.store.recordUnblockCompleted(relockAfter: relockAfter)
                if let minutes = relockAfter.map({ Int($0 / 60) }) {
                    self.statusBanner = StatusBanner(
                        kind: .warning,
                        text: "Unblocked for \(minutes) minutes. Cage slams shut automatically."
                    )
                } else {
                    self.statusBanner = StatusBanner(
                        kind: .warning,
                        text: Roasts.random(from: Roasts.partingShots)
                    )
                }
                self.onStatusAppearanceChanged?()
                onFinished(.success(()))
            } catch {
                self.isBusy = false
                onFinished(.failure(error))
            }
        }
    }

    func installHelper() {
        guard !isBusy else { return }
        isBusy = true
        statusBanner = nil
        let blocker = hostsBlocker

        Task {
            do {
                let installed = try await Task.detached(priority: .userInitiated) {
                    try blocker.installPrivilegedHelper()
                    return blocker.isHelperInstalled()
                }.value
                self.isBusy = false
                self.isHelperInstalled = installed
                self.statusBanner = StatusBanner(
                    kind: installed ? .success : .warning,
                    text: installed
                        ? "1-click helper installed. Blocking is now instant."
                        : "Helper installed, but passwordless sudo check failed."
                )
            } catch {
                self.isBusy = false
                self.statusBanner = StatusBanner(
                    kind: .error,
                    text: error.localizedDescription
                )
            }
        }
    }

    func recordGauntletStarted() {
        store.recordUnblockAttemptStarted()
    }

    func recordGauntletAbandoned() {
        store.recordUnblockAttemptAbandoned()
        statusBanner = StatusBanner(
            kind: .success,
            text: Roasts.random(from: Roasts.bailoutPraise)
        )
    }

    func openBlockedPreview() {
        NSWorkspace.shared.open(blockedPageURL)
    }

    private func startLocalServer() {
        let server = BlockedPageServer(
            snapshotProvider: { [weak self] in
                guard let self else {
                    return StateSnapshot(goals: [], stats: DailyStats(), blockedSince: nil, isBlocked: false)
                }
                return DispatchQueue.main.sync {
                    self.store.snapshot(isBlocked: self.isBlocked)
                }
            },
            onToggleGoal: { [weak self] id in
                DispatchQueue.main.async {
                    self?.store.toggleGoal(id: id)
                }
            }
        )
        do {
            try server.start()
            self.pageServer = server
        } catch {
            self.statusBanner = StatusBanner(kind: .warning, text: "Local block page server failed to start.")
        }
    }

    private func startWatchdog() {
        let url = blockedPageURL
        watchdog.start(
            redirectURLProvider: { url },
            onResult: { [weak self] result in
                DispatchQueue.main.async {
                    guard let self else { return }
                    if result.redirectedCount > 0 {
                        self.store.recordPeekBlocked(count: result.redirectedCount)
                    }
                    if self.automationDeniedBrowsers != result.permissionDeniedBrowsers {
                        self.automationDeniedBrowsers = result.permissionDeniedBrowsers
                    }
                }
            }
        )
    }

    private func startTickTimer() {
        tickTimer?.invalidate()
        tickTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.now = Date()
                if !self.isBlocked, let relockAt = self.store.state.relockAt {
                    if self.now >= relockAt {
                        self.store.clearRelockTimer()
                        self.blockNow()
                    } else {
                        self.onStatusAppearanceChanged?()
                    }
                }
            }
        }
        if let tickTimer {
            RunLoop.main.add(tickTimer, forMode: .common)
        }
    }
}
