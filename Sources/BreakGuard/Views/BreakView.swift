import BreakGuardCore
import SwiftUI

/// Fills one display. Blank while dimming; other displays show the countdown.
struct BreakView: View {
    @ObservedObject var model: AppModel
    let isPrimary: Bool

    var body: some View {
        ZStack {
            Color.black
            if model.engine.phase == .onBreak {
                if !isPrimary {
                    Countdown(model: model, size: 72).opacity(0.6)
                } else if model.escapeOpen {
                    EscapeView(model: model)
                } else {
                    content
                }
            }
        }
        .ignoresSafeArea()
        .environment(\.colorScheme, .dark)
        .foregroundStyle(.white)
    }

    private var content: some View {
        VStack(spacing: 0) {
            Spacer()
            Text("It's time to take a break.")
                .font(.system(size: 34, weight: .semibold))
            Countdown(model: model, size: 132)
                .padding(.vertical, 12)
            Text("Break length: \(AppModel.duration(model.engine.plan.rest))")
                .font(.title3).opacity(0.65)
            Text("Your brain and body need recovery time to maintain performance. Time away from the screen now is better than pushing through exhaustion later.")
                .font(.title3).opacity(0.8)
                .multilineTextAlignment(.center).lineSpacing(4)
                .frame(maxWidth: 560)
                .padding(.top, 28)
            HStack(alignment: .top, spacing: 48) {
                tip("figure.walk", "Try this", model.suggestion.activity, .mint)
                tip("hand.raised.fill", "Avoid this", model.suggestion.avoid, .orange)
            }
            .padding(.top, 48)
            Spacer()
            footer.padding(.bottom, 48)
        }
        .padding(.horizontal, 40)
    }

    private func tip(_ symbol: String, _ title: String, _ text: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: symbol).font(.headline).foregroundStyle(color)
            Text(text).font(.title3).fixedSize(horizontal: false, vertical: true)
        }
        .frame(width: 280, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var footer: some View {
        VStack(spacing: 10) {
            Text(model.escapeSummary).opacity(0.65)
            if model.session.escapeAvailable {
                // Deliberately has no keyboard shortcut.
                Button("Emergency escape…") { model.escapeOpen = true }
                    .buttonStyle(.plain).underline().opacity(0.65).focusable(false)
            } else {
                Text("The next one is available at \(model.nextEscape).").opacity(0.5)
            }
        }
        .font(.callout)
    }
}

struct Countdown: View {
    @ObservedObject var model: AppModel
    let size: CGFloat

    var body: some View {
        Text(model.countdown)
            .font(.system(size: size, weight: .thin).monospacedDigit())
            .accessibilityLabel("Break time remaining")
            .accessibilityValue(AppModel.duration(model.engine.remaining))
    }
}
