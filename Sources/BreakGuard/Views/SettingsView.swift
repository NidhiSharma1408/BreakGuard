import BreakGuardCore
import SwiftUI

struct SettingsView: View {
    @ObservedObject var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var loginEnabled = LoginItem.isEnabled
    @State private var loginMessage: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Settings").font(.headline)
            Toggle("Start the timer when BreakGuard opens", isOn: setting(\.autoStart))
            Toggle("Open BreakGuard at login", isOn: Binding(
                get: { loginEnabled },
                set: { loginMessage = LoginItem.set($0); loginEnabled = LoginItem.isEnabled }))
            if let loginMessage { note(loginMessage) }
            Divider()
            DatePicker("Daily escape reset", selection: resetTime, displayedComponents: .hourAndMinute)
                .fixedSize()
            note("You get one escape in each half of the day, counted from this time. They don't carry over. A new time applies after the current day ends.")
            HStack {
                Spacer()
                Button("Done") { dismiss() }.keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 380)
    }

    private func note(_ text: String) -> some View {
        Text(text).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
    }

    private func setting<T>(_ key: WritableKeyPath<BreakSettings, T>) -> Binding<T> {
        Binding(get: { model.session.settings[keyPath: key] },
                set: { var s = model.session.settings; s[keyPath: key] = $0; model.update(s) })
    }

    private var resetTime: Binding<Date> {
        let minute = setting(\.resetMinute)
        let calendar = Calendar.current
        return Binding(
            get: {
                calendar.date(bySettingHour: minute.wrappedValue / 60, minute: minute.wrappedValue % 60,
                              second: 0, of: Date()) ?? Date()
            },
            set: {
                let c = calendar.dateComponents([.hour, .minute], from: $0)
                minute.wrappedValue = (c.hour ?? 0) * 60 + (c.minute ?? 0)
            })
    }
}
