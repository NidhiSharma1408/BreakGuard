import BreakGuardCore
import SwiftUI

struct HistoryView: View {
    @ObservedObject var model: AppModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let days = model.session.history.sortedDays.reversed()
        VStack(alignment: .leading, spacing: 14) {
            Text("Focus History").font(.headline)
            Text(model.session.history.total == 1
                 ? "1 focus session completed in total" : "\(model.session.history.total) focus sessions completed in total")
                .font(.callout).foregroundStyle(.secondary)
            Divider()
            if days.isEmpty {
                Text("No completed focus sessions yet.")
                    .font(.callout).foregroundStyle(.secondary)
            } else {
                ScrollView {
                    VStack(spacing: 8) {
                        ForEach(Array(days), id: \.day) { entry in
                            HStack {
                                Text(AppModel.displayDay(entry.day))
                                Spacer()
                                Text("\(entry.count)").monospacedDigit().foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                .frame(maxHeight: 260)
            }
            HStack {
                Spacer()
                Button("Done") { dismiss() }.keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 320)
    }
}
