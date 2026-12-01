#if DEBUG
import XCTest

@MainActor
final class SimulatedReadingsUITests: XCTestCase {
    func testBoothVisitorCanAdjustReadingsAndSilenceTheAlarm() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-onboarding.completed", "YES", "-sensorBackend.deviceID", "unlinked-test-sensor"]
        app.launch()
        defer { app.terminate() }

        func openEditor() {
            app.buttons["monitor.settings"].tap()
            let link = app.buttons["settings.simulatedReadings"]
            if !link.isHittable { app.swipeUp() }
            link.tap()
        }
        func back() { app.navigationBars.buttons.firstMatch.tap() }
        func toggleSimulation() {
            let toggle = app.switches["simulation.enabled"]
            let innerSwitch = toggle.switches.firstMatch
            (innerSwitch.exists ? innerSwitch : toggle).tap()
        }
        func expectCondition(_ name: String) {
            let condition = app.descendants(matching: .any).matching(identifier: "simulation.condition").firstMatch
            let matches = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", name),
                                                    object: condition)
            XCTAssertEqual(XCTWaiter.wait(for: [matches], timeout: 4), .completed)
        }

        XCTAssertTrue(app.staticTexts["Your Kitchen Is Unknown"].waitForExistence(timeout: 5))
        openEditor()
        toggleSimulation()
        expectCondition("Normal")
        app.sliders["simulation.airQuality"].adjust(toNormalizedSliderPosition: 0.45)
        app.sliders["simulation.stoveHeat"].adjust(toNormalizedSliderPosition: 0.60)
        expectCondition("Unsafe")
        app.sliders["simulation.presence"].adjust(toNormalizedSliderPosition: 0.40)
        expectCondition("Dangerous")
        back()
        back()
        XCTAssertTrue(app.staticTexts["Your Kitchen Is Dangerous"].waitForExistence(timeout: 5))

        openEditor()
        app.sliders["simulation.stoveHeat"].adjust(toNormalizedSliderPosition: 1)
        expectCondition("Alarm")
        let silence = app.descendants(matching: .any).matching(identifier: "alarm.snoozeSlider").firstMatch
        XCTAssertFalse(silence.exists)
        back()
        XCTAssertTrue(app.buttons["settings.simulatedReadings"].waitForExistence(timeout: 3))
        XCTAssertFalse(silence.exists)
        back()
        XCTAssertTrue(silence.waitForExistence(timeout: 5))
        let thumb = silence.coordinate(withNormalizedOffset: CGVector(dx: 0.07, dy: 0.5))
        thumb.press(forDuration: 0.1, thenDragTo: silence.coordinate(withNormalizedOffset: CGVector(dx: 0.97, dy: 0.5)))
        XCTAssertTrue(app.staticTexts["Your Kitchen Is Alarm"].waitForExistence(timeout: 5))
        openEditor()
        toggleSimulation()
        back()
        back()
        XCTAssertTrue(app.staticTexts["Your Kitchen Is Unknown"].waitForExistence(timeout: 5))
        XCTAssertFalse(silence.exists)
    }
}
#endif
