#if DEBUG
import XCTest

@MainActor
final class SimulatedReadingsUITests: XCTestCase {
    private func launchBoothApp() -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-onboarding.completed", "YES", "-sensorBackend.deviceID", "unlinked-test-sensor"]
        app.launch()
        return app
    }

    private func openSettingsEditor(in app: XCUIApplication) {
        app.buttons["monitor.settings"].tap()
        let link = app.buttons["settings.simulatedReadings"]
        if !link.isHittable { app.swipeUp() }
        link.tap()
    }

    private func back(in app: XCUIApplication) { app.navigationBars.buttons.firstMatch.tap() }

    private func toggleSimulation(in app: XCUIApplication) {
        let toggle = app.switches["simulation.enabled"]
        let innerSwitch = toggle.switches.firstMatch
        (innerSwitch.exists ? innerSwitch : toggle).tap()
    }

    private func expectCondition(_ name: String, in app: XCUIApplication) {
        let condition = app.descendants(matching: .any).matching(identifier: "simulation.condition").firstMatch
        let matches = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", name),
                                                object: condition)
        XCTAssertEqual(XCTWaiter.wait(for: [matches], timeout: 4), .completed)
    }

    func testBoothVisitorCanAdjustReadingsAndSilenceTheAlarm() {
        let app = launchBoothApp()
        defer { app.terminate() }

        XCTAssertTrue(app.staticTexts["Your Kitchen Is Unknown"].waitForExistence(timeout: 5))
        openSettingsEditor(in: app)
        toggleSimulation(in: app)
        expectCondition("Normal", in: app)
        app.sliders["simulation.airQuality"].adjust(toNormalizedSliderPosition: 0.45)
        app.sliders["simulation.stoveHeat"].adjust(toNormalizedSliderPosition: 0.60)
        expectCondition("Unsafe", in: app)
        app.sliders["simulation.presence"].adjust(toNormalizedSliderPosition: 0.40)
        expectCondition("Dangerous", in: app)
        back(in: app)
        back(in: app)
        XCTAssertTrue(app.staticTexts["Your Kitchen Is Dangerous"].waitForExistence(timeout: 5))

        openSettingsEditor(in: app)
        app.sliders["simulation.stoveHeat"].adjust(toNormalizedSliderPosition: 1)
        expectCondition("Alarm", in: app)
        let silence = app.descendants(matching: .any).matching(identifier: "alarm.snoozeSlider").firstMatch
        XCTAssertFalse(silence.exists)
        back(in: app)
        XCTAssertTrue(app.buttons["settings.simulatedReadings"].waitForExistence(timeout: 3))
        XCTAssertFalse(silence.exists)
        back(in: app)
        XCTAssertTrue(silence.waitForExistence(timeout: 5))
        let thumb = silence.coordinate(withNormalizedOffset: CGVector(dx: 0.07, dy: 0.5))
        thumb.press(forDuration: 0.1, thenDragTo: silence.coordinate(withNormalizedOffset: CGVector(dx: 0.97, dy: 0.5)))
        XCTAssertTrue(app.staticTexts["Your Kitchen Is Alarm"].waitForExistence(timeout: 5))
        openSettingsEditor(in: app)
        toggleSimulation(in: app)
        back(in: app)
        back(in: app)
        XCTAssertTrue(app.staticTexts["Your Kitchen Is Unknown"].waitForExistence(timeout: 5))
        XCTAssertFalse(silence.exists)
    }

    func testFloatingPanelSharesSettingsAndPresentsAlarmAfterDismissal() {
        let app = launchBoothApp()
        defer { app.terminate() }
        let shortcut = app.buttons["monitor.simulatedReadings"]
        XCTAssertTrue(shortcut.waitForExistence(timeout: 5))
        XCTAssertGreaterThan(shortcut.frame.midX, app.frame.midX)
        XCTAssertGreaterThan(shortcut.frame.midY, app.frame.midY)
        shortcut.tap()
        toggleSimulation(in: app)
        let air = app.sliders["simulation.airQuality"]
        air.adjust(toNormalizedSliderPosition: 0.45)
        app.sliders["simulation.stoveHeat"].adjust(toNormalizedSliderPosition: 0.60)
        expectCondition("Unsafe", in: app)
        let airValue = air.value as? String
        XCTAssertNotNil(airValue)
        XCTAssertFalse(app.buttons["simulation.close"].exists)
        app.staticTexts["Simulated Readings"].tap()
        XCTAssertTrue(air.isHittable)
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.10, dy: 0.15)).tap()
        XCTAssertTrue(app.staticTexts["Your Kitchen Is Unsafe"].waitForExistence(timeout: 4))

        openSettingsEditor(in: app)
        expectCondition("Unsafe", in: app)
        XCTAssertEqual(air.value as? String, airValue)
        let presence = app.sliders["simulation.presence"]
        presence.adjust(toNormalizedSliderPosition: 0.4)
        let presenceValue = presence.value as? String
        expectCondition("Dangerous", in: app)
        back(in: app)
        back(in: app)
        XCTAssertTrue(app.staticTexts["Your Kitchen Is Dangerous"].waitForExistence(timeout: 4))
        let dashboard = XCTAttachment(screenshot: app.screenshot())
        dashboard.name = "Monitor with slider button"
        dashboard.lifetime = .keepAlways
        add(dashboard)

        shortcut.tap()
        expectCondition("Dangerous", in: app)
        XCTAssertEqual(presence.value as? String, presenceValue)
        for kind in ["stoveHeat", "airQuality", "presence", "roomTemperature", "roomHumidity", "areaPressure"] {
            XCTAssertTrue(app.sliders["simulation." + kind].exists)
        }
        let panel = XCTAttachment(screenshot: app.screenshot())
        panel.name = "Monitor slider panel"
        panel.lifetime = .keepAlways
        add(panel)
        app.sliders["simulation.stoveHeat"].adjust(toNormalizedSliderPosition: 1)
        expectCondition("Alarm", in: app)
        let silence = app.descendants(matching: .any).matching(identifier: "alarm.snoozeSlider").firstMatch
        XCTAssertFalse(silence.exists)
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.10, dy: 0.15)).tap()
        XCTAssertTrue(silence.waitForExistence(timeout: 5))
    }
}
#endif
