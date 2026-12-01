#if DEBUG
import SwiftUI

struct SimulatedReadingsView: View {
    @Binding var monitor: MonitorViewModel
    var isFloatingPanel = false

    var body: some View {
        if isFloatingPanel {
            VStack(spacing: 10) {
                summary("Simulated Readings")
                Divider()
                ViewThatFits(in: .vertical) {
                    panelRows.fixedSize(horizontal: false, vertical: true)
                    ScrollView { panelRows }
                        .scrollBounceBehavior(.basedOnSize)
                }
            }
        } else {
            Form {
                Section { summary("Simulation") }
                Section { sliders }
            }
            .navigationTitle("Simulated Readings")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private func summary(_ title: LocalizedStringKey) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.headline)
                if monitor.usesSimulatedReadings {
                    Text(monitor.displayedStatusValue)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(monitor.showsAlarmStatus ? Color.red : Color.secondary)
                        .accessibilityLabel("Kitchen condition")
                        .accessibilityValue(monitor.displayedStatusValue)
                        .accessibilityIdentifier("simulation.condition")
                }
            }
            Spacer(minLength: 6)
            Toggle("Use simulated readings", isOn: $monitor.usesSimulatedReadings)
                .labelsHidden()
                .accessibilityIdentifier("simulation.enabled")
        }
    }

    private var panelRows: some View {
        VStack(spacing: 10) { sliders }
    }

    private var sliders: some View {
        ForEach(SimulatedReadingControl.all) { control in
            ReadingSlider(control: control, value: $monitor.simulatedReadings[dynamicMember: control.keyPath])
                .disabled(!monitor.usesSimulatedReadings)
        }
    }
}

private struct ReadingSlider: View {
    let control: SimulatedReadingControl
    @Binding var value: Int

    var body: some View {
        let description = control.valueText(at: value)
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(control.title)
                Spacer(minLength: 0)
                Text(description)
                    .fontWeight(.medium)
                    .monospacedDigit()
                    .multilineTextAlignment(.trailing)
            }
            .font(.subheadline)
            .accessibilityHidden(true)
            Slider(value: Binding(get: { Double(value) }, set: { value = Int($0.rounded()) }),
                   in: Double(control.range.lowerBound)...Double(control.range.upperBound)) {
                Text(control.title)
            }
            .accessibilityValue(description)
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: value = min(value + 1, control.range.upperBound)
                case .decrement: value = max(value - 1, control.range.lowerBound)
                @unknown default: break
                }
            }
            .accessibilityIdentifier("simulation.\(control.id)")
            .sensoryFeedback(.selection, trigger: control.feedbackMark(at: value))
        }
    }
}
#endif
