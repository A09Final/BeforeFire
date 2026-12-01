#if DEBUG
import Foundation

struct SimulatedReadingControl: Identifiable {
    let id: MonitorReading.Kind
    let keyPath: WritableKeyPath<SimulatedReadings, Int>
    let range: ClosedRange<Int>

    // These are the travel limits for the booth controls.
    static let all: [Self] = [
        Self(id: .stoveHeat, keyPath: \.stoveTemperatureC, range: 0...300),
        Self(id: .airQuality, keyPath: \.airQualityIndex, range: 0...500),
        Self(id: .presence, keyPath: \.absenceSeconds, range: 0...BoothFuzzyRules.maxAbsenceSeconds),
        Self(id: .roomTemperature, keyPath: \.roomTemperatureC, range: 0...50),
        Self(id: .roomHumidity, keyPath: \.humidityPercent, range: 0...100),
        Self(id: .areaPressure, keyPath: \.pressureHPa, range: 800...1100)
    ]

    var title: String { MonitorReadingsFormatter.title(for: id) }

    func feedbackMark(at value: Int) -> String {
        let bands: [BoothFuzzyRules.Band]
        switch id {
        case .stoveHeat: bands = BoothFuzzyRules.stoveBands
        case .airQuality: return MonitorReadingsFormatter.airQualityText(index: Double(value))
        case .presence:
            if value == 0 { return MonitorReadingsFormatter.ReadingText.detected }
            bands = BoothFuzzyRules.absenceBands
        case .roomTemperature: bands = BoothFuzzyRules.roomBands
        case .roomHumidity: bands = BoothFuzzyRules.humidityBands
        // Pressure has no risk bands. Use a tactile mark every 25 hPa.
        case .areaPressure: return String(value / 25)
        }
        let x = Float(value)
        return bands.reduce(bands[0]) { best, next in
            next.membership(x) > best.membership(x) ? next : best
        }.name
    }

    func valueText(at value: Int) -> String {
        switch id {
        case .stoveHeat, .roomTemperature: "\(value) °C · \(feedbackMark(at: value))"
        case .airQuality: "\(value) · \(feedbackMark(at: value))"
        case .presence:
            if value == 0 { MonitorReadingsFormatter.ReadingText.detected }
            else {
                "\(MonitorReadingsFormatter.ReadingText.notDetected) · \(Duration.seconds(value).formatted(.units(allowed: [.minutes, .seconds], width: .abbreviated)))"
            }
        case .roomHumidity: "\(value)% · \(feedbackMark(at: value))"
        case .areaPressure: "\(value) hPa"
        }
    }
}
#endif
