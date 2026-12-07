#if DEBUG
struct SimulatedReadings: Equatable {
    var stoveTemperatureC = 80
    var airQualityIndex = 75
    var absenceSeconds = 0
    var roomTemperatureC = 30
    var humidityPercent = 60
    var pressureHPa = 1013

    var monitorContent: MonitorContent {
        let isPresent = absenceSeconds == 0
        let result = BoothFuzzyRules.evaluate(stove: Float(stoveTemperatureC), iaq: Float(airQualityIndex),
                                              presence: isPresent, absenceSeconds: Float(absenceSeconds))
        let assessment = KitchenAssessment(condition: result.condition, isValid: result.condition != nil,
                                           ruleID: result.ruleID, absenceDurationSeconds: absenceSeconds)
        let values = SensorReadingsSnapshot.Readings(stoveTemperatureC: Double(stoveTemperatureC),
                                                    iaq: Double(airQualityIndex), presence: isPresent,
                                                    roomTemperatureC: Double(roomTemperatureC),
                                                    roomHumidityRH: Double(humidityPercent),
                                                    pressureHPa: Double(pressureHPa))
        return MonitorContent(connectionTitle: "Simulated readings",
                              statusValue: result.condition?.displayName ?? KitchenGuidance.unknownStatus,
                              isDangerous: result.condition == .alarm,
                              readings: MonitorReadingsFormatter().readings(for: values),
                              assessment: assessment, hasSensorLink: false)
    }
}
#endif
