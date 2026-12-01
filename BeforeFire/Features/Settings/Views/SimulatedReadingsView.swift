#if DEBUG
import SwiftUI

struct SimulatedReadingsView: View {
    @Binding var monitor: MonitorViewModel

    var body: some View {
        Form {
            Section {
                Toggle("Use simulated readings", isOn: $monitor.usesSimulatedReadings)
                    .accessibilityIdentifier("simulation.enabled")
                if monitor.usesSimulatedReadings {
                    LabeledContent("Kitchen condition") {
                        Text(monitor.displayedStatusValue)
                            .bold()
                            .foregroundStyle(monitor.showsAlarmStatus ? MonitorStyle.alarmText : Color.primary)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Kitchen condition")
                    .accessibilityValue(monitor.displayedStatusValue)
                    .accessibilityIdentifier("simulation.condition")
                }
            } footer: {
                Text("If the condition is Alarm, return to Monitor to hear the phone alarm.")
            }

            Section {
                ForEach(SimulatedReadingControl.all) { control in
                    ReadingSlider(control: control, value: $monitor.simulatedReadings[dynamicMember: control.keyPath])
                }
                .disabled(!monitor.usesSimulatedReadings)
            } header: {
                Text("Sensor readings")
            } footer: {
                Text("Stove heat, air quality, and presence determine the simulated condition. Move Presence to the right to set the time away.")
            }
        }
        .navigationTitle("Simulated Readings")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct ReadingSlider: View {
    let control: SimulatedReadingControl
    @Binding var value: Int

    var body: some View {
        let description = control.valueText(at: value)
        VStack(alignment: .leading, spacing: 6) {
            LabeledContent(control.title) {
                Text(description).monospacedDigit().multilineTextAlignment(.trailing)
            }
            .accessibilityHidden(true)
            Slider(value: Binding(get: { Double(value) }, set: { value = Int($0.rounded()) }),
                   in: Double(control.range.lowerBound)...Double(control.range.upperBound), step: 1) {
                Text(control.title)
            }
            .accessibilityValue(description)
            .accessibilityIdentifier("simulation.\(control.id)")
            .sensoryFeedback(.selection, trigger: control.feedbackMark(at: value))
        }
    }
}
#endif
