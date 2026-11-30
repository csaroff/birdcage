import Foundation
import Network

public final class BlockedPageServer: @unchecked Sendable {
    public private(set) var port: UInt16 = 0
    private var listener: NWListener?
    private let queue = DispatchQueue(label: "com.mrnugget.Birdcage.BlockedPageServer")
    private let snapshotProvider: @Sendable () -> StateSnapshot
    private let onToggleGoal: @Sendable (UUID) -> Void

    public var blockedURL: URL {
        URL(string: "http://127.0.0.1:\(port)/blocked")!
    }

    public init(
        snapshotProvider: @escaping @Sendable () -> StateSnapshot,
        onToggleGoal: @escaping @Sendable (UUID) -> Void
    ) {
        self.snapshotProvider = snapshotProvider
        self.onToggleGoal = onToggleGoal
    }

    public func start(preferredPort: UInt16 = 48912) throws {
        stop()
        if let created = try? makeListener(port: preferredPort) {
            listener = created
        } else {
            listener = try makeListener(port: 0)
        }

        guard let listener else { return }
        let ready = DispatchSemaphore(value: 0)
        var startError: Error?

        listener.stateUpdateHandler = { [weak self] state in
            switch state {
            case .ready:
                if let p = listener.port?.rawValue {
                    self?.port = p
                }
                ready.signal()
            case .failed(let error):
                startError = error
                ready.signal()
            default:
                break
            }
        }

        listener.newConnectionHandler = { [weak self] connection in
            self?.handle(connection: connection)
        }

        listener.start(queue: queue)
        _ = ready.wait(timeout: .now() + 3.0)
        if let startError {
            throw startError
        }
    }

    public func stop() {
        listener?.cancel()
        listener = nil
    }

    private func makeListener(port: UInt16) throws -> NWListener {
        let params = NWParameters.tcp
        params.requiredLocalEndpoint = NWEndpoint.hostPort(
            host: .ipv4(.loopback),
            port: NWEndpoint.Port(rawValue: port) ?? .any
        )
        return try NWListener(using: params)
    }

    private func handle(connection: NWConnection) {
        connection.start(queue: queue)
        connection.receive(minimumIncompleteLength: 1, maximumLength: 16384) { [weak self] data, _, _, error in
            guard let self else {
                connection.cancel()
                return
            }
            if error != nil || data == nil {
                connection.cancel()
                return
            }
            let raw = String(data: data ?? Data(), encoding: .utf8) ?? ""
            let response = self.route(request: raw)
            connection.send(content: Data(response.utf8), completion: .contentProcessed { _ in
                connection.cancel()
            })
        }
    }

    private func route(request: String) -> String {
        let firstLine = request.components(separatedBy: "\r\n").first ?? ""
        let parts = firstLine.split(separator: " ")
        let method = parts.count > 0 ? String(parts[0]) : "GET"
        let target = parts.count > 1 ? String(parts[1]) : "/blocked"

        if method == "POST", target.hasPrefix("/toggle-goal") {
            if let comps = URLComponents(string: "http://127.0.0.1" + target),
               let idStr = comps.queryItems?.first(where: { $0.name == "id" })?.value,
               let uuid = UUID(uuidString: idStr)
            {
                onToggleGoal(uuid)
            }
            return httpResponse(status: "200 OK", contentType: "application/json", body: "{\"ok\":true}")
        }

        let snapshot = snapshotProvider()
        let html = Self.renderHTML(snapshot: snapshot)
        return httpResponse(status: "200 OK", contentType: "text/html; charset=utf-8", body: html)
    }

    private func httpResponse(status: String, contentType: String, body: String) -> String {
        let byteLength = body.utf8.count
        return """
        HTTP/1.1 \(status)\r
        Content-Type: \(contentType)\r
        Content-Length: \(byteLength)\r
        Cache-Control: no-store\r
        Connection: close\r
        \r
        \(body)
        """
    }

    public static func htmlEscaped(_ text: String) -> String {
        text
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
            .replacingOccurrences(of: "'", with: "&#39;")
    }

    public static func renderHTML(snapshot: StateSnapshot) -> String {
        let headline = htmlEscaped(Roasts.random(from: Roasts.blockedPageHeadlines))
        let subtitle = htmlEscaped(Roasts.random(from: Roasts.blockedPageSubtitles))
        let focusTime = htmlEscaped(DurationFormatter.short(snapshot.currentFocusSeconds()))
        let peeks = snapshot.stats.peeksBlocked
        let resisted = snapshot.stats.unblockAttemptsAbandoned

        let goalsMarkup: String
        if snapshot.goals.isEmpty {
            goalsMarkup = """
            <div class="empty-goals">
              No goals added yet. Click the Birdcage icon in your menu bar and write down what actually matters today.
            </div>
            """
        } else {
            let items = snapshot.goals.map { goal -> String in
                let checked = goal.done ? "checked" : ""
                let doneClass = goal.done ? "done" : ""
                let escapedText = htmlEscaped(goal.text)
                return """
                <label class="goal \(doneClass)">
                  <input type="checkbox" \(checked) onchange="toggleGoal('\(goal.id.uuidString)', this)" />
                  <span>\(escapedText)</span>
                </label>
                """
            }.joined(separator: "\n")
            goalsMarkup = "<div class=\"goal-list\">\(items)</div>"
        }

        return """
        <!doctype html>
        <html lang="en">
        <head>
          <meta charset="utf-8" />
          <meta name="viewport" content="width=device-width, initial-scale=1" />
          <title>Birdcage — X is blocked</title>
          <style>
            :root {
              color-scheme: dark;
              --bg: #0b0b0d;
              --card: #141418;
              --border: #26262e;
              --text: #f4f4f6;
              --muted: #9a9aa6;
              --accent: #ef4444;
              --green: #22c55e;
            }
            * { box-sizing: border-box; }
            body {
              margin: 0;
              min-height: 100vh;
              background: radial-gradient(circle at top, #1b1114 0%, var(--bg) 52%);
              color: var(--text);
              font-family: -apple-system, BlinkMacSystemFont, "SF Pro Display", "Inter", system-ui, sans-serif;
              display: flex;
              align-items: center;
              justify-content: center;
              padding: 32px;
            }
            .wrap {
              width: 100%;
              max-width: 660px;
            }
            .badge {
              display: inline-flex;
              align-items: center;
              gap: 8px;
              font-size: 12px;
              font-weight: 700;
              letter-spacing: 0.1em;
              text-transform: uppercase;
              color: #fca5a5;
              background: rgba(239, 68, 68, 0.14);
              border: 1px solid rgba(239, 68, 68, 0.35);
              padding: 6px 12px;
              border-radius: 999px;
              margin-bottom: 18px;
            }
            h1 {
              margin: 0 0 12px;
              font-size: clamp(28px, 5vw, 42px);
              line-height: 1.08;
              letter-spacing: -0.03em;
            }
            .subtitle {
              margin: 0 0 28px;
              font-size: 17px;
              line-height: 1.5;
              color: var(--muted);
            }
            .card {
              background: var(--card);
              border: 1px solid var(--border);
              border-radius: 16px;
              padding: 22px 24px;
              margin-bottom: 18px;
            }
            .card-title {
              font-size: 12px;
              font-weight: 700;
              letter-spacing: 0.08em;
              text-transform: uppercase;
              color: var(--muted);
              margin: 0 0 14px;
            }
            .goal-list {
              display: flex;
              flex-direction: column;
              gap: 10px;
            }
            .goal {
              display: flex;
              align-items: flex-start;
              gap: 12px;
              padding: 10px 12px;
              border-radius: 10px;
              background: rgba(255,255,255,0.03);
              border: 1px solid rgba(255,255,255,0.05);
              cursor: pointer;
              font-size: 16px;
              line-height: 1.4;
              transition: background 0.15s ease;
            }
            .goal:hover { background: rgba(255,255,255,0.06); }
            .goal input {
              margin-top: 3px;
              width: 18px;
              height: 18px;
              accent-color: var(--green);
              cursor: pointer;
            }
            .goal.done span {
              text-decoration: line-through;
              color: var(--muted);
            }
            .empty-goals {
              color: var(--muted);
              font-size: 15px;
              line-height: 1.5;
            }
            .stats {
              display: grid;
              grid-template-columns: repeat(3, 1fr);
              gap: 12px;
            }
            .stat {
              background: var(--card);
              border: 1px solid var(--border);
              border-radius: 14px;
              padding: 16px;
              text-align: center;
            }
            .stat-value {
              font-size: 24px;
              font-weight: 700;
              letter-spacing: -0.02em;
              margin-bottom: 4px;
            }
            .stat-label {
              font-size: 12px;
              color: var(--muted);
            }
            .footer {
              margin-top: 22px;
              font-size: 13px;
              color: #6b6b76;
              text-align: center;
            }
          </style>
        </head>
        <body>
          <main class="wrap">
            <div class="badge">Birdcage Active</div>
            <h1>\(headline)</h1>
            <p class="subtitle">\(subtitle)</p>

            <section class="card">
              <div class="card-title">Your Actual Goals For Today</div>
              \(goalsMarkup)
            </section>

            <section class="stats">
              <div class="stat">
                <div class="stat-value">\(focusTime)</div>
                <div class="stat-label">Focused today</div>
              </div>
              <div class="stat">
                <div class="stat-value">\(peeks)</div>
                <div class="stat-label">Peeks caught</div>
              </div>
              <div class="stat">
                <div class="stat-value">\(resisted)</div>
                <div class="stat-label">Urges defeated</div>
              </div>
            </section>

            <p class="footer">Close this tab (⌘W) and get back to what you were doing. Really want X? Face the Walk of Shame in the menu bar.</p>
          </main>
          <script>
            async function toggleGoal(id, el) {
              el.closest('.goal').classList.toggle('done', el.checked);
              try {
                await fetch('/toggle-goal?id=' + encodeURIComponent(id), { method: 'POST' });
              } catch (_) {}
            }
          </script>
        </body>
        </html>
        """
    }
}
