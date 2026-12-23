import BreakGuardCore
import SwiftUI

struct MainView: View {
    @ObservedObject var model: AppModel
    @State private var showingSettings = false
    @State private var showingHistory = false

    var body: some View {
        VStack(spacing: 20) {
            status
            controls
            Divider()
            durations
            Divider()
            HStack {
                Label(model.completedSummary, systemImage: "checkmark.circle")
                Spacer()
                Button("History…") { showingHistory = true }
            }
            HStack {
                Label(model.escapeSummary, systemImage: "lifepreserver")
                Spacer()
                Button("Settings…") { showingSettings = true }
            }
            if model.saveFailed {
                Label("BreakGuard can't save its state. Check that your disk isn't full.",
                      systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.red).font(.callout)
            }
        }
        .padding(24)
        .frame(width: 420)
        .sheet(isPresented: $showingSettings) { SettingsView(model: model) }
        .sheet(isPresented: $showingHistory) { HistoryView(model: model) }
    }

    private var status: some View {
        let engine = model.engine
        let running = engine.phase == .working || engine.phase == .onBreak
        let total = engine.phase == .onBreak ? engine.plan.rest : engine.plan.work
        return VStack(spacing: 14) {
            ZStack {
                Circle().stroke(.quaternary, lineWidth: 8)
                Circle()
                    .trim(from: 0, to: running ? engine.remaining / total : 0)
                    .stroke(.teal, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                VStack(spacing: 2) {
                    Text(running ? model.countdown : "--:--")
                        .font(.system(size: 40, weight: .light).monospacedDigit())
                    Text(phaseName).foregroundStyle(.secondary)
                }
            }
            .frame(width: 180, height: 180)
            Text(detail)
                .font(.callout).foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var phaseName: String {
        switch model.engine.phase {
        case .idle: return "Not started"
        case .working: return "Working"
        case .onBreak: return "Break"
        case .paused: return "Paused"
        }
    }

    private var detail: String {
        switch model.engine.phase {
        case .idle: return "Press Start to begin your first work interval."
        case .paused: return "No breaks will be enforced until you continue."
        case .working, .onBreak:
            return model.engine.pausePending
                ? "Pausing after this cycle. The current break still applies."
                : "Your screen dims before each break."
        }
    }

    private var controls: some View {
        let title: String
        switch model.engine.phase {
        case .idle: title = "Start"
        case .paused: title = "Continue"
        default: title = model.engine.pausePending ? "Cancel Pause" : "Pause After This Cycle"
        }
        return Button(action: model.togglePause) { Text(title).frame(minWidth: 170) }
            .controlSize(.large)
    }

    private var durations: some View {
        let s = model.session.settings
        return VStack(alignment: .leading, spacing: 10) {
            row("Work", \.workDuration, step: 300, BreakSettings.workRange)
            row("Break", \.breakDuration, step: 60, BreakSettings.breakRange)
            row("Dimming before break", \.dimDuration, step: 30, BreakSettings.dimRange.lowerBound ... s.maxDim)
            Text("Changes apply from the next cycle.").font(.caption).foregroundStyle(.secondary)
        }
    }

    private func row(_ title: String, _ key: WritableKeyPath<BreakSettings, Double>,
                     step: Double, _ range: ClosedRange<Double>) -> some View {
        let value = Binding(
            get: { model.session.settings[keyPath: key] },
            set: { var s = model.session.settings; s[keyPath: key] = $0; model.update(s) })
        return Stepper(value: value, in: range, step: step) {
            HStack {
                Text(title)
                Spacer()
                Text(AppModel.duration(value.wrappedValue)).monospacedDigit().foregroundStyle(.secondary)
            }
        }
    }
}
