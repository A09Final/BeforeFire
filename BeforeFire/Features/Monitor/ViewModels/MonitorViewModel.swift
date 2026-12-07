import Foundation

struct MonitorViewModel {
    private enum PreviewSource {
        case off, preset
        #if DEBUG
        case readings(MonitorContent)
        #endif
    }

    private var liveContent: MonitorContent
    private var previewSource = PreviewSource.off {
        didSet {
            #if DEBUG
            if !usesSimulatedReadings || content.assessment?.validCondition != .alarm {
                didPresentBoothAlarm = false
            }
            #endif
        }
    }
    private var content: MonitorContent {
        #if DEBUG
        if case .readings(let simulated) = previewSource { return simulated }
        #endif
        return liveContent
    }

    var connectionTitle: String { content.connectionTitle }
    var statusValue: String { content.statusValue }
    let statusHeading = MonitorStyle.statusHeading

    private let previewStoveTemperatureC = 180
    private let previewAbsenceDurationSeconds = 240

    // These values are fixed examples for the developer preview.
    var isActionGuidanceVisible: Bool {
        get {
            if case .preset = previewSource { return true }
            return false
        }
        set {
            if newValue { previewSource = .preset }
            else if isActionGuidanceVisible { previewSource = .off }
        }
    }
    var previewCondition: MonitorPreviewCondition = .unsafe
    var activePreviewCondition: MonitorPreviewCondition? {
        isActionGuidanceVisible ? previewCondition : nil
    }

    #if DEBUG
    private var didPresentBoothAlarm = false

    mutating func takePendingBoothAlarm() -> Bool {
        guard usesSimulatedReadings, content.assessment?.validCondition == .alarm, !didPresentBoothAlarm else {
            return false
        }
        didPresentBoothAlarm = true
        return true
    }

    var simulatedReadings = SimulatedReadings() {
        didSet {
            if usesSimulatedReadings { previewSource = .readings(simulatedReadings.monitorContent) }
        }
    }
    var usesSimulatedReadings: Bool {
        get {
            if case .readings = previewSource { return true }
            return false
        }
        set {
            if newValue { previewSource = .readings(simulatedReadings.monitorContent) }
            else if usesSimulatedReadings { previewSource = .off }
        }
    }
    #endif

    init(connectionTitle: String, statusValue: String, readings: [MonitorReading]) {
        self.init(content: MonitorContent(connectionTitle: connectionTitle, statusValue: statusValue,
                                         isDangerous: false, readings: readings))
    }

    init(content: MonitorContent) {
        liveContent = content
    }

    /// Shows new status and sensor values. The developer preview still replaces them while it is on.
    mutating func show(_ content: MonitorContent) {
        liveContent = content
    }

    private var previewAirQualityDescription: String {
        switch previewCondition {
        case .normal: "Good"
        case .unsafe: "Lightly Polluted"
        case .dangerous, .alarm: "Heavily Polluted"
        }
    }

    var readings: [MonitorReading] {
        guard isActionGuidanceVisible else {
            return content.readings
        }
        if previewCondition == .normal { return Self.mockContent.readings }

        let previewReadings = content.hasSensorLink ? content.readings : Self.mockContent.readings
        return previewReadings.map { reading in
            switch reading.id {
            case .stoveHeat:
                return MonitorReading(
                    id: reading.id,
                    title: reading.title,
                    value: String(previewStoveTemperatureC),
                    unit: "°C",
                    spokenValue: "\(previewStoveTemperatureC) degrees Celsius"
                )

            case .airQuality:
                return MonitorReading(
                    id: reading.id,
                    title: reading.title,
                    value: previewAirQualityDescription,
                    unit: nil,
                    spokenValue: previewAirQualityDescription
                )

            case .presence:
                return MonitorReading(
                    id: reading.id,
                    title: reading.title,
                    value: "Not Detected",
                    unit: nil,
                    spokenValue: "No person detected for \(previewAbsenceDurationSeconds) seconds."
                )

            case .roomTemperature, .roomHumidity, .areaPressure:
                return reading
            }
        }
    }

    var statusTitle: String {
        "\(statusHeading)\n\(statusValue)"
    }

    var displayedStatusValue: String {
        activePreviewCondition?.rawValue ?? statusValue
    }

    var displayedStatusTitle: String {
        "\(statusHeading)\n\(displayedStatusValue)"
    }

    var actionGuidance: String? {
        currentAssessment.flatMap(KitchenGuidance.monitorMessage)
    }

    var isAlarmPreview: Bool {
        #if DEBUG
        if usesSimulatedReadings { return content.assessment?.validCondition == .alarm }
        #endif
        return activePreviewCondition == .alarm
    }

    /// Shows the status in the alarm color for the preview or for a live alarm condition.
    var showsAlarmStatus: Bool {
        if isActionGuidanceVisible { return previewCondition == .dangerous || previewCondition == .alarm }
        return content.assessment?.validCondition?.usesAlarmColor == true || content.isDangerous
    }

    var readingAlertCondition: MonitorPreviewCondition? {
        switch currentAssessment?.validCondition {
        case .warning1: .unsafe
        case .warning2: .dangerous
        case .alarm: .alarm
        case .normal, nil: nil
        }
    }

    func readingAlertCondition(for kind: MonitorReading.Kind) -> MonitorPreviewCondition? {
        let reason: KitchenConditionReason
        switch kind {
        case .stoveHeat: reason = .highHeat
        case .airQuality: reason = .poorAirQuality
        case .presence: reason = .noPresence
        default: return nil
        }
        guard currentAssessment?.reasons.contains(reason) == true else { return nil }
        return readingAlertCondition
    }

    private var currentAssessment: KitchenAssessment? {
        isActionGuidanceVisible ? previewCondition.assessment : content.assessment
    }

    static let unlinked = MonitorViewModel(content: MonitorReadingsFormatter().content(for: .notConfigured))
    static let mock = MonitorViewModel(content: mockContent)

    /// Example values for the developer preview and tests.
    static let mockContent = MonitorContent(
        connectionTitle: "Hub connected",
        statusValue: "Normal",
        isDangerous: false,
        readings: [
            MonitorReading(
                id: .stoveHeat,
                title: "Stove Heat",
                value: "80",
                unit: "°C",
                spokenValue: "80 degrees Celsius"
            ),
            MonitorReading(
                id: .airQuality,
                title: "Air Quality",
                value: "Good",
                unit: nil,
                spokenValue: "Good"
            ),
            MonitorReading(
                id: .presence,
                title: "Presence",
                value: "Detected",
                unit: nil,
                spokenValue: "Detected"
            ),
            MonitorReading(
                id: .roomTemperature,
                title: "Room Temperature",
                value: "30",
                unit: "°C",
                spokenValue: "30 degrees Celsius"
            ),
            MonitorReading(
                id: .roomHumidity,
                title: "Room Humidity",
                value: "60",
                unit: "%",
                spokenValue: "60 percent"
            ),
            MonitorReading(
                id: .areaPressure,
                title: MonitorReadingsFormatter.title(for: .areaPressure),
                value: "1,013",
                unit: "hPa",
                spokenValue: "1,013 hectopascals"
            )
        ]
    )
}
