#if DEBUG
/// Local evaluation of the supplied FuzzyKompor rules for booth readings.
nonisolated enum BoothFuzzyRules {
    struct Result: Equatable {
        let condition: KitchenCondition?
        let score: Float?
        let ruleID: Int?
    }

    struct Band {
        let name: String
        let a, b, c, d: Float

        // An open right side represents the firmware's right shoulder.
        init(_ name: String, _ a: Float, _ b: Float, _ c: Float = .infinity, _ d: Float = .infinity) {
            self.name = name
            (self.a, self.b, self.c, self.d) = (a, b, c, d)
        }

        func membership(_ x: Float) -> Float {
            guard x >= a, x <= d else { return 0 }
            if x < b { return (x - a) / (b - a) }
            if x <= c { return 1 }
            return (d - x) / (d - c)
        }
    }

    static let stoveBands = [
        Band("Normal", 0, 0, 150, 160), Band("Medium", 150, 160, 190, 210),
        Band("High", 190, 210, 240, 250), Band("Very high", 240, 250)
    ]
    static let absenceBands = [
        Band("Short", 0, 0, 150, 210), Band("Quite long", 150, 210, 270, 330),
        Band("Long", 270, 330, 390, 450), Band("Very long", 390, 450)
    ]
    static let maxAbsenceSeconds = 600
    static let roomBands = [Band("Low", 0, 0, 16, 20), Band("Normal", 16, 20, 28, 32), Band("High", 28, 32)]
    static let humidityBands = [Band("Dry", 0, 0, 35, 45), Band("Normal", 35, 45, 55, 65), Band("Moist", 55, 65)]

    private static let airBands = [
        Band("Excellent", 0, 0, 45, 55), Band("Good", 45, 55, 95, 105),
        Band("Lightly Polluted", 95, 105, 145, 155), Band("Moderately Polluted", 145, 155, 195, 205),
        Band("Heavily Polluted", 195, 205, 245, 255), Band("Severely Polluted", 245, 255, 345, 355),
        Band("Extremely Polluted", 345, 355, 500, 500)
    ]

    /// Keep the firmware's grouping when adding single-precision memberships for a tie.
    private struct Match {
        let strength, mean: Float

        init(_ a: Float, _ b: Float) {
            strength = min(a, b)
            mean = (a + b) / 2
        }

        init(_ a: Float, _ b: Float, _ c: Float) {
            strength = min(a, b, c)
            mean = (a + (b + c)) / 3
        }

        init(_ a: Float, _ b: Float, _ c: Float, _ d: Float) {
            strength = min(a, b, c, d)
            mean = ((a + b) + (c + d)) / 4
        }
    }

    private struct Support {
        var strength: Float = 0
        var mean: Float = 0
        var ruleID: Int?

        mutating func include(_ id: Int, _ match: Match) {
            guard match.strength > 0, match.strength >= strength else { return }
            // Rules arrive in ID order. An exact tie keeps the smaller ID.
            guard match.strength > strength || match.mean > mean else { return }
            strength = match.strength
            mean = match.mean
            ruleID = id
        }
    }

    static func evaluate(stove: Float, iaq: Float, presence: Bool, absenceSeconds: Float) -> Result {
        let heat = stoveBands.map { $0.membership(stove) }
        let air = airBands.map { $0.membership(iaq) }
        let duration = min(absenceSeconds, Float(maxAbsenceSeconds))
        let away = absenceBands.map { $0.membership(duration) }
        let present: Float = presence ? 1 : 0
        let absent: Float = 1 - present
        let (normalHeat, mediumHeat, highHeat, veryHighHeat) = (heat[0], heat[1], heat[2], heat[3])
        let clean = max(air[0], air[1]), light = air[2], moderate = air[3]
        let heavyToExtreme = max(air[4], air[5], air[6])
        let short = away[0], veryLong = away[3]
        let shortOrQuite = max(short, away[1]), quiteOrLong = max(away[1], away[2])
        let longOrVeryLong = max(away[2], veryLong)
        let shortToLong = max(short, quiteOrLong), quiteToVeryLong = max(away[1], longOrVeryLong)

        var normal = Support(), unsafe = Support(), dangerous = Support(), alarm = Support()
        normal.include(1, Match(normalHeat, clean))
        normal.include(2, Match(normalHeat, light, shortToLong))
        unsafe.include(3, Match(normalHeat, light, absent, veryLong))
        normal.include(4, Match(normalHeat, moderate, shortOrQuite))
        unsafe.include(5, Match(normalHeat, moderate, absent, longOrVeryLong))
        normal.include(6, Match(normalHeat, heavyToExtreme, present))
        unsafe.include(7, Match(normalHeat, heavyToExtreme, absent))

        normal.include(8, Match(mediumHeat, clean, short))
        unsafe.include(9, Match(mediumHeat, clean, absent, quiteOrLong))
        dangerous.include(10, Match(mediumHeat, clean, absent, veryLong))
        normal.include(11, Match(mediumHeat, light, present))
        unsafe.include(12, Match(mediumHeat, light, absent, shortOrQuite))
        dangerous.include(13, Match(mediumHeat, light, absent, longOrVeryLong))
        unsafe.include(14, Match(mediumHeat, moderate, short))
        dangerous.include(15, Match(mediumHeat, moderate, absent, quiteToVeryLong))
        unsafe.include(16, Match(mediumHeat, heavyToExtreme, present))
        dangerous.include(17, Match(mediumHeat, heavyToExtreme, absent))

        normal.include(18, Match(highHeat, clean, present))
        unsafe.include(19, Match(highHeat, clean, absent, shortOrQuite))
        dangerous.include(20, Match(highHeat, clean, absent, longOrVeryLong))
        unsafe.include(21, Match(highHeat, light, short))
        dangerous.include(22, Match(highHeat, light, absent, quiteToVeryLong))
        unsafe.include(23, Match(highHeat, moderate, present))
        dangerous.include(24, Match(highHeat, moderate, absent))
        dangerous.include(25, Match(highHeat, heavyToExtreme))

        dangerous.include(26, Match(veryHighHeat, clean, shortOrQuite))
        alarm.include(27, Match(veryHighHeat, clean, absent, longOrVeryLong))
        dangerous.include(28, Match(veryHighHeat, light, short))
        alarm.include(29, Match(veryHighHeat, light, absent, quiteToVeryLong))
        dangerous.include(30, Match(veryHighHeat, moderate, present))
        alarm.include(31, Match(veryHighHeat, moderate, absent))
        alarm.include(32, Match(veryHighHeat, heavyToExtreme))

        return centroid(normal: normal, unsafe: unsafe, dangerous: dangerous, alarm: alarm)
    }

    private static let outputSamples = (0...200).map { index in
        let score = Float(index) * 0.5
        return (score: score, weight: Float(index == 0 || index == 200 ? 0.5 : 1),
                normal: Band("Normal", 0, 0, 15, 35).membership(score),
                unsafe: Band("Unsafe", 15, 35, 40, 60).membership(score),
                dangerous: Band("Dangerous", 40, 60, 65, 85).membership(score),
                alarm: Band("Alarm", 65, 85, 100, 100).membership(score))
    }

    private static func centroid(normal: Support, unsafe: Support, dangerous: Support, alarm: Support) -> Result {
        var numerator: Float = 0, denominator: Float = 0
        for sample in outputSamples {
            let membership = max(min(normal.strength, sample.normal), min(unsafe.strength, sample.unsafe),
                                 min(dangerous.strength, sample.dangerous), min(alarm.strength, sample.alarm))
            numerator += sample.weight * sample.score * membership
            denominator += sample.weight * membership
        }
        guard denominator > 0 else { return Result(condition: nil, score: nil, ruleID: nil) }
        let score = numerator / denominator
        let winner: (KitchenCondition, Support)
        switch score {
        case ..<25: winner = (.normal, normal)
        case ..<50: winner = (.warning1, unsafe)
        case ..<75: winner = (.warning2, dangerous)
        default: winner = (.alarm, alarm)
        }
        return Result(condition: winner.0, score: score, ruleID: winner.1.ruleID)
    }
}
#endif
