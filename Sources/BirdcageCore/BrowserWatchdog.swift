import AppKit
import Foundation

public struct WatchdogSweepResult: Sendable {
    public let redirectedCount: Int
    public let permissionDeniedBrowsers: [String]
}

public final class BrowserWatchdog: @unchecked Sendable {
    private struct SupportedBrowser {
        let name: String
        let bundleIdentifier: String
        let isSafari: Bool
    }

    private static let browsers: [SupportedBrowser] = [
        SupportedBrowser(name: "Google Chrome", bundleIdentifier: "com.google.Chrome", isSafari: false),
        SupportedBrowser(name: "Brave Browser", bundleIdentifier: "com.brave.Browser", isSafari: false),
        SupportedBrowser(name: "Arc", bundleIdentifier: "company.thebrowser.Browser", isSafari: false),
        SupportedBrowser(name: "Safari", bundleIdentifier: "com.apple.Safari", isSafari: true),
    ]

    private let queue = DispatchQueue(label: "com.mrnugget.Birdcage.BrowserWatchdog", qos: .utility)
    private var timer: DispatchSourceTimer?
    private var isSweeping = false

    public init() {}

    public func start(
        redirectURLProvider: @escaping @Sendable () -> URL,
        onResult: @escaping @Sendable (WatchdogSweepResult) -> Void
    ) {
        stop()
        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(deadline: .now(), repeating: .milliseconds(900), leeway: .milliseconds(200))
        timer.setEventHandler { [weak self] in
            self?.sweep(redirectURL: redirectURLProvider(), onResult: onResult)
        }
        self.timer = timer
        timer.resume()
    }

    public func stop() {
        timer?.cancel()
        timer = nil
    }

    public func sweepOnce(
        redirectURL: URL,
        onResult: @escaping @Sendable (WatchdogSweepResult) -> Void
    ) {
        queue.async { [weak self] in
            self?.sweep(redirectURL: redirectURL, onResult: onResult)
        }
    }

    private func sweep(
        redirectURL: URL,
        onResult: @escaping @Sendable (WatchdogSweepResult) -> Void
    ) {
        guard !isSweeping else { return }
        isSweeping = true
        defer { isSweeping = false }

        let runningBundleIDs = Set(
            NSWorkspace.shared.runningApplications.compactMap { $0.bundleIdentifier }
        )

        var totalRedirected = 0
        var denied: [String] = []

        for browser in Self.browsers where runningBundleIDs.contains(browser.bundleIdentifier) {
            let outcome = sweepBrowser(browser, redirectURL: redirectURL.absoluteString)
            totalRedirected += outcome.redirected
            if outcome.permissionDenied {
                denied.append(browser.name)
            }
        }

        onResult(WatchdogSweepResult(redirectedCount: totalRedirected, permissionDeniedBrowsers: denied))
    }

    private func sweepBrowser(
        _ browser: SupportedBrowser,
        redirectURL: String
    ) -> (redirected: Int, permissionDenied: Bool) {
        let listScript: String
        if browser.isSafari {
            listScript = """
            tell application "\(browser.name)"
                set out to ""
                repeat with w from 1 to (count of windows)
                    try
                        repeat with t from 1 to (count of tabs of window w)
                            try
                                set u to URL of tab t of window w
                                if u is not missing value then
                                    set out to out & w & tab & t & tab & u & linefeed
                                end if
                            end try
                        end repeat
                    end try
                end repeat
                return out
            end tell
            """
        } else {
            listScript = """
            tell application "\(browser.name)"
                set out to ""
                repeat with w from 1 to (count of windows)
                    try
                        repeat with t from 1 to (count of tabs of window w)
                            try
                                set u to URL of tab t of window w
                                if u is not missing value then
                                    set out to out & w & tab & t & tab & u & linefeed
                                end if
                            end try
                        end repeat
                    end try
                end repeat
                return out
            end tell
            """
        }

        let (status, stdout, stderr) = runOsaScript(listScript)
        if status != 0 {
            let isDenied = stderr.contains("-1743") || stderr.localizedCaseInsensitiveContains("Not authorized")
            return (0, isDenied)
        }

        var matches: [(Int, Int)] = []
        for line in stdout.split(separator: "\n") {
            let parts = line.split(separator: "\t", maxSplits: 2, omittingEmptySubsequences: false)
            guard parts.count == 3,
                  let w = Int(parts[0]),
                  let t = Int(parts[1])
            else { continue }
            let url = String(parts[2])
            if URLMatcher.isBlockedURL(url) {
                matches.append((w, t))
            }
        }

        guard !matches.isEmpty else {
            return (0, false)
        }

        let escapedTarget = redirectURL
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")

        let redirectStatements = matches.map { w, t in
            "try\nset URL of tab \(t) of window \(w) to \"\(escapedTarget)\"\nend try"
        }.joined(separator: "\n")

        let redirectScript = """
        tell application "\(browser.name)"
        \(redirectStatements)
        end tell
        """
        _ = runOsaScript(redirectScript)
        return (matches.count, false)
    }

    private func runOsaScript(_ source: String) -> (Int32, String, String) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        process.arguments = ["-e", source]
        let outPipe = Pipe()
        let errPipe = Pipe()
        process.standardOutput = outPipe
        process.standardError = errPipe
        do {
            try process.run()
            var outData = Data()
            var errData = Data()
            let group = DispatchGroup()
            group.enter()
            DispatchQueue.global(qos: .utility).async {
                outData = outPipe.fileHandleForReading.readDataToEndOfFile()
                group.leave()
            }
            group.enter()
            DispatchQueue.global(qos: .utility).async {
                errData = errPipe.fileHandleForReading.readDataToEndOfFile()
                group.leave()
            }
            group.wait()
            process.waitUntilExit()
            let out = String(data: outData, encoding: .utf8) ?? ""
            let err = String(data: errData, encoding: .utf8) ?? ""
            return (process.terminationStatus, out, err)
        } catch {
            return (-1, "", error.localizedDescription)
        }
    }
}
