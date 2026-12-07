import AppKit
import BirdcageCore
import SwiftUI

struct UnblockGauntletView: View {
    @ObservedObject var controller: AppController
    let onClose: () -> Void

    @State private var roast: String = Roasts.random(from: Roasts.unblockRoasts)
    @State private var unblockError: String? = nil

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()

            VStack(alignment: .leading, spacing: 16) {
                roastCard
                goalsCard
                passPicker

                if let unblockError {
                    Text(unblockError)
                        .font(.system(size: 12))
                        .foregroundStyle(.red)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(22)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)

            Divider()
            bailoutFooter
        }
        .frame(width: 540)
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text("THE WALK OF SHAME")
                    .font(.system(size: 11, weight: .heavy, design: .monospaced))
                    .foregroundStyle(.red)
                Text("Pick how long you need")
                    .font(.system(size: 18, weight: .bold))
            }

            Spacer()

            if let remaining = controller.relockRemainingSeconds, remaining > 0 {
                Text("Pass: \(DurationFormatter.countdown(remaining))")
                    .font(.system(size: 12, weight: .heavy, design: .monospaced))
                    .foregroundStyle(.orange)
            }
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 16)
    }

    // MARK: - Roast

    private var roastCard: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "flame.fill")
                .font(.system(size: 20))
                .foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 4) {
                Text(roast)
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
    }

    // MARK: - Goals

    private var goalsCard: some View {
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
                ForEach(controller.store.unfinishedGoals.prefix(3)) { goal in
                    HStack(spacing: 8) {
                        Image(systemName: "arrow.right.circle.fill")
                            .foregroundStyle(.green)
                            .font(.system(size: 12))
                        Text(goal.text)
                            .font(.system(size: 13, weight: .medium))
                            .lineLimit(1)
                    }
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color.primary.opacity(0.045)))
    }

    // MARK: - Pass picker

    private var passPicker: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("HOW LONG DO YOU NEED?")
                .font(.system(size: 10.5, weight: .bold))
                .foregroundStyle(.secondary)

            HStack(spacing: 10) {
                ForEach(PassDuration.allCases) { duration in
                    passButton(duration)
                }
            }

            Text("The cage slams shut when the pass runs out. Then you're back here.")
                .font(.system(size: 11))
                .foregroundStyle(.tertiary)

            Button {
                performUnblock(relockAfter: nil)
            } label: {
                Text("No timer — stays open until I lock it myself")
                    .font(.system(size: 11))
                    .underline()
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            .disabled(controller.isBusy)
        }
    }

    private func passButton(_ duration: PassDuration) -> some View {
        Button {
            performUnblock(relockAfter: duration.seconds)
        } label: {
            VStack(spacing: 3) {
                Text(duration.buttonTitle)
                    .font(.system(size: 15, weight: .bold))
                    .monospacedDigit()
                Text("auto-relocks")
                    .font(.system(size: 10.5))
                    .opacity(0.85)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 11)
        }
        .buttonStyle(.borderedProminent)
        .tint(tint(for: duration))
        .disabled(controller.isBusy)
    }

    /// Shorter passes are the easy path, so they get the friendlier color.
    private func tint(for duration: PassDuration) -> Color {
        switch duration {
        case .oneMinute: return .green
        case .fiveMinutes: return .orange
        case .fifteenMinutes: return .red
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
        .padding(.horizontal, 22)
        .padding(.vertical, 14)
        .background(Color.green.opacity(0.06))
    }
}
