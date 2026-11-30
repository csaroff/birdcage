import AppKit
import BirdcageCore
import Combine
import SwiftUI

struct UnblockGauntletView: View {
    @ObservedObject var controller: AppController
    let onClose: () -> Void

    // Stage 1..5
    @State private var stage: Int
    @State private var isWindowActive: Bool = true

    init(controller: AppController, initialStage: Int = 1, onClose: @escaping () -> Void) {
        self.controller = controller
        self.onClose = onClose
        self._stage = State(initialValue: initialStage)
    }

    // Stage 1: Reality Check
    @State private var stage1Roast: String = Roasts.random(from: Roasts.stage1Roasts)
    @State private var selectedExcuseIndex: Int? = nil
    @State private var stage1Remaining: Int = 10

    // Stage 2: No-Paste Confession
    @State private var targetConfession: String = Roasts.random(from: Roasts.confessions)
    @State private var typedConfession: String = ""
    @State private var pasteAttempts: Int = 0
    @State private var pasteBanner: String? = nil

    // Stage 3: Moving Target ("Chase Your Dignity")
    @State private var dodgeClicks: Int = 0
    @State private var dodgesLeftForTarget: Int = 2
    @State private var targetPosition: CGPoint = CGPoint(x: 240, y: 92)
    @State private var dodgeStatusText: String = Roasts.dodgeTaunts[0]

    // Stage 4: Prefrontal Cortex Math (3 problems)
    @State private var mathSolved: Int = 0
    @State private var currentMath: MathChallenge = MathChallenge.generate()
    @State private var mathInput: String = ""
    @State private var mathFeedback: String? = nil

    // Stage 5: 15-Second Hold of Shame
    @State private var isHolding: Bool = false
    @State private var holdElapsed: Double = 0.0
    @State private var holdCompleted: Bool = false
    @State private var earlyReleaseNote: String? = nil
    @State private var unblockError: String? = nil

    private let secondTimer = Timer.publish(every: 1.0, on: .main, in: .common).autoconnect()
    private let holdTimer = Timer.publish(every: 0.05, on: .main, in: .common).autoconnect()

    private let holdTargetSeconds: Double = 15.0

    var body: some View {
        VStack(spacing: 0) {
            topBar
            Divider()

            Group {
                switch stage {
                case 1: stage1View
                case 2: stage2View
                case 3: stage3View
                case 4: stage4View
                default: stage5View
                }
            }
            .padding(24)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)

            Divider()
            bailoutFooter
        }
        .frame(width: 620, height: 620)
        .onReceive(secondTimer) { _ in
            if stage == 1 && isWindowActive && stage1Remaining > 0 {
                stage1Remaining -= 1
            }
        }
        .onReceive(holdTimer) { _ in
            guard stage == 5 && !holdCompleted else { return }
            if isHolding && isWindowActive {
                holdElapsed = min(holdTargetSeconds, holdElapsed + 0.05)
                if holdElapsed >= holdTargetSeconds {
                    holdCompleted = true
                    isHolding = false
                    earlyReleaseNote = nil
                }
            } else if holdElapsed > 0 {
                let formatted = String(format: "%.1f", holdElapsed)
                earlyReleaseNote = isWindowActive
                    ? "Let go at \(formatted)s! Almost showed self-control. Back to zero."
                    : "Switched windows at \(formatted)s! Eyes on the shame button. Back to zero."
                holdElapsed = 0
                isHolding = false
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didResignActiveNotification)) { _ in
            isWindowActive = false
            isHolding = false
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            isWindowActive = true
        }
    }

    // MARK: - Top Bar

    private var topBar: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text("THE WALK OF SHAME")
                    .font(.system(size: 11, weight: .heavy, design: .monospaced))
                    .foregroundStyle(.red)
                Text(stageTitle)
                    .font(.system(size: 18, weight: .bold))
            }

            Spacer()

            HStack(spacing: 6) {
                ForEach(1...5, id: \.self) { step in
                    Capsule()
                        .fill(step <= stage ? Color.red : Color.primary.opacity(0.14))
                        .frame(width: step == stage ? 26 : 14, height: 6)
                }
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 16)
    }

    private var stageTitle: String {
        switch stage {
        case 1: return "Step 1 of 5: Confront Your Goals"
        case 2: return "Step 2 of 5: Type Your Confession"
        case 3: return "Step 3 of 5: Chase Your Dignity"
        case 4: return "Step 4 of 5: Wake Up Your Prefrontal Cortex"
        default: return "Step 5 of 5: The 15-Second Hold of Shame"
        }
    }

    // MARK: - Stage 1: Reality Check

    private var stage1View: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Roast card
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "flame.fill")
                    .font(.system(size: 20))
                    .foregroundStyle(.orange)
                VStack(alignment: .leading, spacing: 4) {
                    Text(stage1Roast)
                        .font(.system(size: 14, weight: .semibold))
                        .fixedSize(horizontal: false, vertical: true)
                    let lasted = DurationFormatter.short(controller.store.currentSessionDuration(now: controller.now))
                    let peeks = controller.store.todayStats.peeksBlocked
                    Text("You lasted \(lasted). Caught peeking today: \(peeks) \(peeks == 1 ? "time" : "times").")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 10).fill(Color.orange.opacity(0.11)))

            // Unfinished goals confrontation
            VStack(alignment: .leading, spacing: 6) {
                Text("WHAT YOU SAID YOU'D ACTUALLY DO TODAY:")
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundStyle(.secondary)
                if controller.store.unfinishedGoals.isEmpty {
                    Text("You didn't even write down any goals yet, and you're already trying to open X. Bold strategy.")
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                        .italic()
                } else {
                    ForEach(controller.store.unfinishedGoals.prefix(4)) { goal in
                        HStack(spacing: 8) {
                            Image(systemName: "arrow.right.circle.fill")
                                .foregroundStyle(.green)
                                .font(.system(size: 12))
                            Text(goal.text)
                                .font(.system(size: 13, weight: .medium))
                        }
                    }
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 10).fill(Color.primary.opacity(0.045)))

            // Excuse picker
            VStack(alignment: .leading, spacing: 8) {
                Text("PICK YOUR PATHETIC EXCUSE:")
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundStyle(.secondary)

                ForEach(Array(Roasts.excuses.enumerated()), id: \.offset) { idx, excuse in
                    Button {
                        selectedExcuseIndex = idx
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: selectedExcuseIndex == idx ? "largecircle.fill.circle" : "circle")
                                .foregroundStyle(selectedExcuseIndex == idx ? .red : .secondary)
                            Text(excuse)
                                .font(.system(size: 12.5))
                                .foregroundStyle(.primary)
                                .multilineTextAlignment(.leading)
                            Spacer()
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(
                            RoundedRectangle(cornerRadius: 8)
                                .fill(selectedExcuseIndex == idx ? Color.red.opacity(0.12) : Color.primary.opacity(0.03))
                        )
                    }
                    .buttonStyle(.plain)
                }
            }

            Spacer(minLength: 0)

            HStack {
                if !isWindowActive && stage1Remaining > 0 {
                    Label("Hey! Eyes on the shame window! Timer paused.", systemImage: "eye.trianglebadge.exclamationmark")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.orange)
                } else if stage1Remaining > 0 {
                    Text("Sit with your choices for \(stage1Remaining)s...")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
                Spacer()
                Button(stage1Remaining > 0 ? "Wait \(stage1Remaining)s..." : "Continue My Downfall →") {
                    stage = 2
                }
                .buttonStyle(.borderedProminent)
                .tint(.red)
                .disabled(stage1Remaining > 0 || selectedExcuseIndex == nil)
            }
        }
    }

    // MARK: - Stage 2: No-Paste Confession

    private var stage2View: some View {
        let isExactMatch = typedConfession == targetConfession
        return VStack(alignment: .leading, spacing: 14) {
            Text("Type the exact confession below, character for character. Copy-paste is disabled.")
                .font(.system(size: 13))
                .foregroundStyle(.secondary)

            // Live highlighted target confession
            Text(highlightedTarget())
                .font(.system(size: 14.5, weight: .medium, design: .monospaced))
                .lineSpacing(5)
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 10)
                        .fill(Color.primary.opacity(0.05))
                )
                .textSelection(.disabled)

            if let pasteBanner {
                HStack(spacing: 8) {
                    Image(systemName: "hand.raised.fill")
                        .foregroundStyle(.red)
                    Text(pasteBanner)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.red)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 8).fill(Color.red.opacity(0.12)))
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("YOUR CONFESSION:")
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundStyle(.secondary)

                NoPasteTextEditor(text: $typedConfession) {
                    pasteAttempts += 1
                    pasteBanner = pasteAttempts == 1
                        ? "Caught trying to Cmd+V your dignity away. Type every shameful letter."
                        : "Attempt #\(pasteAttempts) to paste! Truly shameless. Use your fingers."
                }
                .frame(height: 120)
                .background(
                    RoundedRectangle(cornerRadius: 10)
                        .fill(Color(nsColor: .textBackgroundColor))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .strokeBorder(isExactMatch ? Color.green : Color.primary.opacity(0.18), lineWidth: 1.5)
                )
            }

            Spacer(minLength: 0)

            HStack {
                Text("\(typedConfession.count) / \(targetConfession.count) characters")
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(isExactMatch ? .green : .secondary)
                Spacer()
                Button("I Have Signed My Shame →") {
                    stage = 3
                    moveTargetRandomly(within: CGSize(width: 572, height: 220))
                }
                .buttonStyle(.borderedProminent)
                .tint(.red)
                .disabled(!isExactMatch)
            }
        }
    }

    private func highlightedTarget() -> AttributedString {
        let targetChars = Array(targetConfession)
        let typedChars = Array(typedConfession)
        var result = AttributedString()

        var mismatchFound = false
        for (idx, ch) in targetChars.enumerated() {
            var piece = AttributedString(String(ch))
            if idx < typedChars.count {
                if !mismatchFound && typedChars[idx] == ch {
                    piece.foregroundColor = .green
                } else {
                    mismatchFound = true
                    piece.foregroundColor = .red
                    piece.backgroundColor = Color.red.opacity(0.18)
                }
            } else {
                piece.foregroundColor = .secondary
            }
            result.append(piece)
        }
        return result
    }

    // MARK: - Stage 3: Moving Target ("Chase Your Dignity")

    private var stage3View: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(dodgeStatusText)
                    .font(.system(size: 13.5, weight: .semibold))
                    .fixedSize(horizontal: false, vertical: true)
                Spacer()
                Text("\(dodgeClicks) / 5")
                    .font(.system(size: 14, weight: .heavy, design: .monospaced))
                    .foregroundStyle(.red)
            }

            GeometryReader { geo in
                ZStack {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(Color.primary.opacity(0.04))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .strokeBorder(style: StrokeStyle(lineWidth: 1, dash: [5, 5]))
                                .foregroundStyle(Color.primary.opacity(0.16))
                        )

                    if dodgeClicks < 5 {
                        let label = Roasts.dodgeButtonLabels[min(dodgeClicks, Roasts.dodgeButtonLabels.count - 1)]
                        Button {
                            dodgeClicks += 1
                            dodgeStatusText = Roasts.dodgeTaunts[min(dodgeClicks, Roasts.dodgeTaunts.count - 1)]
                            if dodgeClicks < 5 {
                                dodgesLeftForTarget = dodgeClicks >= 2 ? 2 : 1
                                moveTargetRandomly(within: geo.size)
                            }
                        } label: {
                            Text(label)
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(Capsule().fill(Color.red))
                        }
                        .buttonStyle(.plain)
                        .position(clampedPosition(targetPosition, in: geo.size))
                        .onHover { hovering in
                            if hovering && dodgesLeftForTarget > 0 {
                                dodgesLeftForTarget -= 1
                                dodgeStatusText = "Too slow! Chasing tweets around a box like a cat with a laser pointer."
                                withAnimation(.spring(response: 0.22, dampingFraction: 0.72)) {
                                    moveTargetRandomly(within: geo.size)
                                }
                            }
                        }
                    } else {
                        VStack(spacing: 8) {
                            Image(systemName: "hand.thumbsdown.fill")
                                .font(.system(size: 28))
                                .foregroundStyle(.orange)
                            Text("You caught all 5. Truly inspiring dedication to avoiding real work.")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .frame(height: 240)

            Spacer(minLength: 0)

            HStack {
                Spacer()
                Button("Proceed To Math Punishment →") {
                    currentMath = MathChallenge.generate()
                    mathInput = ""
                    mathFeedback = nil
                    stage = 4
                }
                .buttonStyle(.borderedProminent)
                .tint(.red)
                .disabled(dodgeClicks < 5)
            }
        }
    }

    private func clampedPosition(_ pt: CGPoint, in size: CGSize) -> CGPoint {
        let padX: CGFloat = 86
        let padY: CGFloat = 28
        let x = min(max(pt.x, padX), max(padX, size.width - padX))
        let y = min(max(pt.y, padY), max(padY, size.height - padY))
        return CGPoint(x: x, y: y)
    }

    private func moveTargetRandomly(within size: CGSize) {
        let padX: CGFloat = 86
        let padY: CGFloat = 28
        let maxX = max(padX + 10, size.width - padX)
        let maxY = max(padY + 10, size.height - padY)

        // Pick a spot noticeably away from current position
        var candidate = CGPoint(
            x: CGFloat.random(in: padX...maxX),
            y: CGFloat.random(in: padY...maxY)
        )
        for _ in 0..<8 {
            let dx = candidate.x - targetPosition.x
            let dy = candidate.y - targetPosition.y
            if hypot(dx, dy) > 130 { break }
            candidate = CGPoint(
                x: CGFloat.random(in: padX...maxX),
                y: CGFloat.random(in: padY...maxY)
            )
        }
        targetPosition = candidate
    }

    // MARK: - Stage 4: Prefrontal Cortex Check

    private var stage4View: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Solve 3 mental arithmetic problems in a row to prove you're awake and not just running on pure lizard-brain autopilot.")
                .font(.system(size: 13))
                .foregroundStyle(.secondary)

            HStack(spacing: 8) {
                ForEach(0..<3, id: \.self) { idx in
                    HStack(spacing: 6) {
                        Image(systemName: idx < mathSolved ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(idx < mathSolved ? .green : .secondary)
                        Text("Problem \(idx + 1)")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(
                        RoundedRectangle(cornerRadius: 8)
                            .fill(idx < mathSolved ? Color.green.opacity(0.14) : Color.primary.opacity(0.04))
                    )
                }
            }

            if mathSolved < 3 {
                VStack(spacing: 14) {
                    Text(currentMath.prompt)
                        .font(.system(size: 36, weight: .bold, design: .rounded))
                        .monospacedDigit()

                    HStack(spacing: 10) {
                        TextField("Answer", text: $mathInput)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(size: 18, design: .monospaced))
                            .frame(width: 140)
                            .multilineTextAlignment(.center)
                            .onSubmit(checkMathAnswer)

                        Button("Submit", action: checkMathAnswer)
                            .buttonStyle(.borderedProminent)
                            .tint(.red)
                    }

                    if let mathFeedback {
                        Text(mathFeedback)
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(.orange)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 26)
                .background(RoundedRectangle(cornerRadius: 12).fill(Color.primary.opacity(0.04)))
            } else {
                VStack(spacing: 8) {
                    Image(systemName: "brain.head.profile")
                        .font(.system(size: 30))
                        .foregroundStyle(.green)
                    Text("Congrats, your brain works. Still want to waste it on X?")
                        .font(.system(size: 14, weight: .semibold))
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 36)
                .background(RoundedRectangle(cornerRadius: 12).fill(Color.green.opacity(0.08)))
            }

            Spacer(minLength: 0)

            HStack {
                Spacer()
                Button("Final Step: The Hold of Shame →") {
                    stage = 5
                }
                .buttonStyle(.borderedProminent)
                .tint(.red)
                .disabled(mathSolved < 3)
            }
        }
    }

    private func checkMathAnswer() {
        if currentMath.isCorrect(mathInput) {
            mathSolved += 1
            mathInput = ""
            mathFeedback = nil
            if mathSolved < 3 {
                currentMath = MathChallenge.generate()
            }
        } else {
            mathFeedback = Roasts.random(from: Roasts.mathWrongRoasts)
            mathInput = ""
            currentMath = MathChallenge.generate()
        }
    }

    // MARK: - Stage 5: The 15-Second Hold of Shame

    private var stage5View: some View {
        let progress = min(1.0, holdElapsed / holdTargetSeconds)
        let tickerText = Roasts.holdTicker.last(where: { holdElapsed >= $0.threshold })?.text
            ?? Roasts.holdTicker[0].text

        return VStack(alignment: .leading, spacing: 16) {
            if !controller.store.unfinishedGoals.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("STARE AT YOUR UNFINISHED GOALS WHILE YOU HOLD:")
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundStyle(.secondary)
                    ForEach(controller.store.unfinishedGoals.prefix(3)) { goal in
                        HStack(spacing: 8) {
                            Image(systemName: "circle")
                                .font(.system(size: 11))
                                .foregroundStyle(.orange)
                            Text(goal.text)
                                .font(.system(size: 13, weight: .semibold))
                        }
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 10).fill(Color.primary.opacity(0.05)))
            }

            Text(tickerText)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(holdCompleted ? .orange : .primary)
                .fixedSize(horizontal: false, vertical: true)

            if let earlyReleaseNote {
                Text(earlyReleaseNote)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(.red)
            }

            if !holdCompleted {
                // Press-and-hold bar button
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(Color.red.opacity(0.14))

                    GeometryReader { geo in
                        RoundedRectangle(cornerRadius: 12)
                            .fill(Color.red.opacity(0.85))
                            .frame(width: geo.size.width * progress)
                    }

                    HStack {
                        Image(systemName: isHolding ? "hand.tap.fill" : "hand.tap")
                        Text(isHolding
                             ? String(format: "HOLDING... %.1fs / %.0fs (don't let go)", holdElapsed, holdTargetSeconds)
                             : "PRESS AND HOLD FOR 15 SECONDS")
                            .font(.system(size: 14, weight: .heavy, design: .monospaced))
                    }
                    .foregroundStyle(progress > 0.45 ? .white : .primary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .frame(height: 64)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { _ in
                            if !isHolding {
                                earlyReleaseNote = nil
                                isHolding = true
                            }
                        }
                        .onEnded { _ in
                            isHolding = false
                        }
                )
            } else {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Fine. You survived all 5 stages. Choose how much damage you want to do:")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)

                    HStack(spacing: 12) {
                        Button {
                            performUnblock(relockAfter: 15 * 60)
                        } label: {
                            VStack(spacing: 3) {
                                Text("15-Minute Pass")
                                    .font(.system(size: 13.5, weight: .bold))
                                Text("Auto-relocks in 15 min")
                                    .font(.system(size: 11))
                                    .opacity(0.85)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.orange)
                        .disabled(controller.isBusy)

                        Button {
                            performUnblock(relockAfter: nil)
                        } label: {
                            VStack(spacing: 3) {
                                Text("Full Unblock")
                                    .font(.system(size: 13.5, weight: .bold))
                                Text("Coward mode (manual relock)")
                                    .font(.system(size: 11))
                                    .opacity(0.8)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                        }
                        .buttonStyle(.bordered)
                        .tint(.red)
                        .disabled(controller.isBusy)
                    }

                    if let unblockError {
                        Text(unblockError)
                            .font(.system(size: 12))
                            .foregroundStyle(.red)
                    }
                }
            }

            Spacer(minLength: 0)
        }
    }

    private func performUnblock(relockAfter: TimeInterval?) {
        unblockError = nil
        controller.completeUnblock(relockAfter: relockAfter) { result in
            switch result {
            case .success:
                onClose()
            case .failure(let error):
                unblockError = error.localizedDescription
            }
        }
    }

    // MARK: - Bailout Footer (Always Easy, Always Inviting)

    private var bailoutFooter: some View {
        HStack {
            Text("Still time to keep your dignity.")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)

            Spacer()

            Button {
                controller.recordGauntletAbandoned()
                onClose()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.shield.fill")
                    Text("Never Mind — Back To Work")
                        .fontWeight(.semibold)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
            }
            .buttonStyle(.borderedProminent)
            .tint(.green)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 14)
        .background(Color.green.opacity(0.06))
    }
}
