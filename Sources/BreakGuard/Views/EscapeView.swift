import BreakGuardCore
import SwiftUI

struct EscapeView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        let result = model.validator.check(model.escapeText)
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .firstTextBaseline) {
                Text("Emergency escape").font(.system(size: 30, weight: .semibold))
                Spacer()
                Text(model.countdown).font(.title2.monospacedDigit()).opacity(0.65)
            }
            Label("This uses up one of your limited escapes. \(model.escapeSummary).",
                  systemImage: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
            Text("Regularly pushing past your body's need for rest can lead to exhaustion and burnout. If this is urgent, write at least two full sentences in your own words: why breaks matter, and why you need to skip this one.")
                .lineSpacing(3).opacity(0.85)
                .fixedSize(horizontal: false, vertical: true)
            TypingOnlyEditor(text: $model.escapeText)
                .frame(height: 170)
                .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(.white.opacity(0.25)))
            HStack(alignment: .top) {
                Text(result.problem ?? "Thank you. You can confirm the escape now.")
                Spacer()
                Text("\(result.characters) / \(model.validator.minimumCharacters) characters").monospacedDigit()
            }
            .font(.callout).opacity(0.7)
            HStack {
                Button("Return to break") { model.escapeOpen = false }
                Spacer()
                Button("Use escape and resume work") { model.confirmEscape() }
                    .disabled(!result.isValid || !model.session.escapeAvailable)
            }
            .controlSize(.large)
            .padding(.top, 6)
        }
        .font(.title3)
        .frame(width: 620)
    }
}
