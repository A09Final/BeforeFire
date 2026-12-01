#if DEBUG
import Testing
@testable import BeforeFire

@MainActor
struct SimulatedReadingsTests {
    // Each row selects one firmware rule at full strength.
    @Test(arguments: [
        (1, 80, 75, 0), (2, 80, 125, 240), (3, 80, 125, 500),
        (4, 80, 175, 0), (5, 80, 175, 360), (6, 80, 225, 0), (7, 80, 225, 1),
        (8, 180, 75, 0), (9, 180, 75, 240), (10, 180, 75, 500),
        (11, 180, 125, 0), (12, 180, 125, 240), (13, 180, 125, 360),
        (14, 180, 175, 0), (15, 180, 175, 240), (16, 180, 225, 0), (17, 180, 225, 240),
        (18, 220, 75, 0), (19, 220, 75, 240), (20, 220, 75, 360), (21, 220, 125, 0),
        (22, 220, 125, 240), (23, 220, 175, 0), (24, 220, 175, 1), (25, 220, 225, 0),
        (26, 260, 75, 0), (27, 260, 75, 360), (28, 260, 125, 0), (29, 260, 125, 240),
        (30, 260, 175, 0), (31, 260, 175, 1), (32, 260, 225, 0)
    ])
    func matchesFirmwareRule(id: Int, stove: Int, iaq: Int, away: Int) {
        let result = BoothFuzzyRules.evaluate(stove: Float(stove), iaq: Float(iaq),
                                              presence: away == 0, absenceSeconds: Float(away))
        #expect(result.ruleID == id)
        #expect(result.condition == KitchenRuleMessages.rules[id]?.condition)
    }

    @Test func matchesFirmwareAtOverlapsAndScoreBoundaries() throws {
        // The mean breaks an equal-strength tie between rules 1 and 2.
        let tie = BoothFuzzyRules.evaluate(stove: 80, iaq: 100, presence: true, absenceSeconds: 0)
        #expect(tie.ruleID == 2)
        #expect(abs(try #require(tie.score) - 15.1374998) < 0.0001)
        let edge = BoothFuzzyRules.evaluate(stove: 155, iaq: 105, presence: false, absenceSeconds: 450)
        #expect(edge.score == 50)
        #expect(edge.condition == .warning2)
        #expect(edge.ruleID == 13)
        let mixture = BoothFuzzyRules.evaluate(stove: 151, iaq: 50, presence: false, absenceSeconds: 500)
        #expect(mixture.condition == .warning1)
        #expect(mixture.ruleID == nil)
        #expect(abs(try #require(mixture.score) - 25.689827) < 0.0001)
        let invalid = BoothFuzzyRules.evaluate(stove: 80, iaq: 501, presence: true, absenceSeconds: 0)
        #expect(invalid.condition == nil && invalid.score == nil && invalid.ruleID == nil)
        #expect(BoothFuzzyRules.evaluate(stove: 180, iaq: 75, presence: false, absenceSeconds: 900)
                == BoothFuzzyRules.evaluate(stove: 180, iaq: 75, presence: false, absenceSeconds: 600))
    }

    @Test func sliderReadingsReplaceThePresetAndRestoreTheLatestLiveContent() {
        var monitor = MonitorViewModel.unlinked
        monitor.isActionGuidanceVisible = true
        monitor.previewCondition = .dangerous
        monitor.usesSimulatedReadings = true
        #expect(!monitor.isActionGuidanceVisible)
        #expect(monitor.displayedStatusValue == "Normal")
        monitor.simulatedReadings = SimulatedReadings(stoveTemperatureC: 180, airQualityIndex: 220, absenceSeconds: 240,
                                                     roomTemperatureC: 28, humidityPercent: 55, pressureHPa: 1002)
        #expect(monitor.displayedStatusValue == "Dangerous")
        #expect(monitor.showsAlarmStatus)
        #expect(monitor.readings.map(\.value) == ["180", "Heavily Polluted", "Not Detected", "28", "55", "1002"])
        #expect(monitor.actionGuidance == KitchenRuleMessages.rules[17]?.notificationTemplate)
        monitor.show(MonitorContent(connectionTitle: "Sensor offline", statusValue: "Offline",
                                    isDangerous: false, readings: []))
        #expect(monitor.displayedStatusValue == "Dangerous")
        monitor.simulatedReadings.roomTemperatureC = 0
        monitor.simulatedReadings.humidityPercent = 100
        monitor.simulatedReadings.pressureHPa = 800
        #expect(monitor.displayedStatusValue == "Dangerous")
        #expect(Array(monitor.readings.suffix(3)).map(\.value) == ["0", "100", "800"])
        monitor.usesSimulatedReadings = false
        #expect(monitor.displayedStatusValue == "Offline" && monitor.readings.isEmpty)
        monitor.usesSimulatedReadings = true
        monitor.isActionGuidanceVisible = true
        #expect(!monitor.usesSimulatedReadings && monitor.previewCondition == .dangerous)
    }

    @Test func alarmIsConsumedOncePerSimulatedAlarmEpisode() {
        var monitor = MonitorViewModel.mock
        func expectPendingAlarm(_ expected: Bool) {
            let pending = monitor.takePendingBoothAlarm()
            #expect(pending == expected)
        }
        monitor.usesSimulatedReadings = true
        monitor.simulatedReadings.airQualityIndex = 220
        monitor.simulatedReadings.stoveTemperatureC = 260
        expectPendingAlarm(true)
        monitor.simulatedReadings.pressureHPa += 1
        expectPendingAlarm(false)
        monitor.simulatedReadings.stoveTemperatureC = 80
        expectPendingAlarm(false)
        monitor.simulatedReadings.stoveTemperatureC = 260
        expectPendingAlarm(true)
        monitor.usesSimulatedReadings = false
        monitor.isActionGuidanceVisible = true
        monitor.previewCondition = .alarm
        expectPendingAlarm(false)
        monitor.usesSimulatedReadings = true
        monitor.simulatedReadings.airQualityIndex = 75
        expectPendingAlarm(false)
    }

    @Test func hapticsChangeAtReadingBoundaries() throws {
        let controls = SimulatedReadingControl.all
        #expect(controls.map(\.id) == MonitorReadingsFormatter.cardOrder)
        let air = try #require(controls.first { $0.id == .airQuality })
        for (boundary, nextClass) in [(50, "Good"), (100, "Lightly Polluted"), (150, "Moderately Polluted"),
                                      (200, "Heavily Polluted"), (250, "Severely Polluted"), (350, "Extremely Polluted")] {
            #expect(air.feedbackMark(at: boundary - 1) == air.feedbackMark(at: boundary))
            #expect(air.feedbackMark(at: boundary + 1) == nextClass)
            #expect(air.feedbackMark(at: boundary) != air.feedbackMark(at: boundary + 1))
        }
        for (kind, below, next) in [(MonitorReading.Kind.stoveHeat, 155, 156), (.presence, 0, 1),
                                    (.presence, 300, 301), (.roomTemperature, 30, 31),
                                    (.roomHumidity, 60, 61), (.areaPressure, 999, 1000)] {
            let control = try #require(controls.first { $0.id == kind })
            #expect(control.feedbackMark(at: below) != control.feedbackMark(at: next))
            #expect(control.feedbackMark(at: next) == control.feedbackMark(at: next + 1))
        }
    }
}
#endif
