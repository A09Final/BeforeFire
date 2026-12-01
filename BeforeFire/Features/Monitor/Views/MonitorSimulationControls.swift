#if DEBUG
import SwiftUI

struct MonitorSimulationControls: View {
    @Binding var monitor: MonitorViewModel
    @Binding var isExpanded: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var glass

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            if isExpanded {
                Color.black.opacity(0.2)
                    .ignoresSafeArea()
                    .onTapGesture { close() }
                    .accessibilityHidden(true)
            }
            GlassEffectContainer {
                if isExpanded {
                    SimulatedReadingsView(monitor: $monitor, isFloatingPanel: true)
                        .padding(16)
                        .frame(maxWidth: 400)
                        .background {
                            // Keep taps in the panel padding off the dismissible backdrop.
                            Color.clear.contentShape(.rect(cornerRadius: 28))
                                .onTapGesture {}
                                .accessibilityHidden(true)
                        }
                        .glassEffect(.regular.tint(.black.opacity(0.22)), in: .rect(cornerRadius: 28))
                        .glassEffectID("readings", in: glass)
                        .accessibilityAddTraits(.isModal)
                        .accessibilityAction(.escape, close)
                } else {
                    Button {
                        withAnimation(animation) { isExpanded = true }
                    } label: {
                        Image(systemName: "slider.horizontal.3")
                            .font(.title3.weight(.semibold))
                            .frame(width: MonitorStyle.settingsButtonSize, height: MonitorStyle.settingsButtonSize)
                            .contentShape(.circle)
                    }
                    .buttonStyle(.plain)
                    .glassEffect(.regular.interactive(), in: .circle)
                    .glassEffectID("readings", in: glass)
                    .accessibilityLabel("Simulated Readings")
                    .accessibilityIdentifier("monitor.simulatedReadings")
                }
            }
            .padding(.horizontal, MonitorStyle.pageHorizontalInset)
            .padding(.vertical, 4)
        }
    }

    private var animation: Animation? { reduceMotion ? nil : .smooth(duration: 0.25) }

    private func close() {
        withAnimation(animation) { isExpanded = false }
    }
}
#endif
