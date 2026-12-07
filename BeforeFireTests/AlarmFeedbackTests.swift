import AVFAudio
import Foundation
import Testing
import UIKit
@testable import BeforeFire

@MainActor
struct AlarmFeedbackTests {
    private let start = Date(timeIntervalSince1970: 1000)

    #if DEBUG
    @Test func boothAlarmRingsOnlyInForegroundAndSilenceEndsThePreview() {
        let output = RecordingAlarmFeedback()
        let model = AlarmPreviewModel(feedback: output)
        model.presentBoothAlarm()
        #expect(model.isAlarmScreenVisible && !model.isAlarmPresented)
        #expect(output.requests.isEmpty)
        model.setApplicationActive(true)
        model.setApplicationActive(false)
        model.setApplicationActive(true)
        model.dismissBoothAlarm()
        #expect(output.requests == [true, false, true, false])
        #expect(!model.isAlarmScreenVisible)
        #expect(!model.alarmState.isSnoozed)
    }

    @Test func liveAlarmTakesPriorityOverBoothAlarm() {
        let output = RecordingAlarmFeedback()
        let model = AlarmPreviewModel(feedback: output)
        model.setApplicationActive(true)
        model.presentBoothAlarm()
        let id = "DAPUR_A1B2C3"
        model.handleLiveReading(.init(deviceID: id, condition: .alarm), linkedDeviceID: id)
        #expect(model.isAlarmPresented && !model.isBoothAlarmPresented)
        model.dismissBoothAlarm()
        model.presentBoothAlarm()
        #expect(!model.isBoothAlarmPresented && model.isAlarmScreenVisible)
        #expect(output.requests == [true])
        model.isAlarmScreenVisible = false
        #expect(output.requests == [true, false])
    }
    #endif

    @Test func feedbackNeedsAnOpenAlarmAndAnActiveApp() {
        let output = RecordingAlarmFeedback()
        let model = AlarmPreviewModel(feedback: output)
        model.isAlarmPresented = true
        #expect(output.requests.isEmpty)
        model.setApplicationActive(true)
        #expect(output.requests == [true])
        model.isAlarmPresented = false
        #expect(output.requests == [true, false])
        model.setApplicationActive(false)
        model.setApplicationActive(true)
        #expect(output.requests == [true, false])
    }

    @Test func liveAlarmOpensOnceAndPreservesSnoozeUntilAConfirmedNewEvent() {
        let output = RecordingAlarmFeedback()
        let model = AlarmPreviewModel(feedback: output)
        let deviceID = "DAPUR_A1B2C3"
        let alarm = SensorReadingsSnapshot(deviceID: deviceID, condition: .alarm)
        model.setApplicationActive(true)
        model.handleLiveReading(alarm, linkedDeviceID: deviceID)
        #expect(model.isAlarmPresented)
        #expect(output.requests == [true])

        model.snooze(at: start)
        let deadline = model.alarmState.snoozeEndsAt
        model.handleLiveReading(alarm, linkedDeviceID: deviceID)
        #expect(model.alarmState.snoozeEndsAt == deadline)
        #expect(output.requests == [true, false])

        model.isAlarmPresented = false
        model.resumeAlarm()
        model.handleLiveReading(.init(deviceID: deviceID, condition: .normal, isStale: true), linkedDeviceID: deviceID)
        model.handleLiveReading(alarm, linkedDeviceID: deviceID)
        #expect(!model.isAlarmPresented)

        model.handleLiveReading(.init(deviceID: deviceID, condition: .warning2), linkedDeviceID: deviceID)
        model.handleLiveReading(alarm, linkedDeviceID: deviceID)
        #expect(!model.isAlarmPresented)

        model.handleLiveReading(.init(deviceID: deviceID, condition: .normal,
                                      readings: .init(stoveTemperatureC: 60, iaq: 30, presence: false)),
                                linkedDeviceID: deviceID)
        model.handleLiveReading(alarm, linkedDeviceID: deviceID)
        #expect(model.isAlarmPresented)
        #expect(output.requests == [true, false, true])
    }

    @Test func alarmStaysActiveUntilAllSensorsConfirmNormal() {
        let output = RecordingAlarmFeedback()
        let model = AlarmPreviewModel(feedback: output)
        let deviceID = "DAPUR_A1B2C3"
        let readings = SensorReadingsSnapshot.Readings(stoveTemperatureC: 60, iaq: 30, presence: false)
        model.setApplicationActive(true)
        model.handleLiveReading(.init(deviceID: deviceID, condition: .alarm), linkedDeviceID: deviceID)

        let unconfirmed: [SensorReadingsSnapshot] = [
            .init(deviceID: deviceID, condition: .warning1, readings: readings),
            .init(deviceID: deviceID, condition: .warning2, readings: readings),
            .init(deviceID: deviceID, condition: .normal, readings: readings, unavailableSensors: ["radar"]),
            .init(deviceID: deviceID, condition: .normal),
            .init(deviceID: deviceID, condition: .normal, readings: readings, isStale: true),
            .init(deviceID: deviceID, condition: .normal, readings: readings, connection: .offline),
            .init(deviceID: deviceID, condition: .normal, conditionIsValid: false, readings: readings),
            .init(deviceID: "DAPUR_123456", condition: .normal, readings: readings)
        ]
        for snapshot in unconfirmed {
            model.handleLiveReading(snapshot, linkedDeviceID: deviceID)
            #expect(model.isAlarmPresented)
        }
        #expect(output.requests == [true])

        model.handleLiveReading(.init(deviceID: deviceID, condition: .normal, readings: readings), linkedDeviceID: deviceID)
        #expect(!model.isAlarmPresented)
        #expect(output.requests == [true, false])
    }

    @Test func recoveryMustBeNewerThanTheAlarm() {
        let model = AlarmPreviewModel(feedback: RecordingAlarmFeedback())
        let deviceID = "DAPUR_A1B2C3"
        model.setApplicationActive(true)
        model.handleLiveReading(.init(deviceID: deviceID, condition: .alarm, measuredAt: start),
                                linkedDeviceID: deviceID)
        let readings = SensorReadingsSnapshot.Readings(stoveTemperatureC: 60, iaq: 30, presence: false)
        for time in [nil, start.addingTimeInterval(-1), start] {
            model.handleLiveReading(.init(deviceID: deviceID, condition: .normal, readings: readings, measuredAt: time),
                                    linkedDeviceID: deviceID)
            #expect(model.isAlarmPresented)
        }

        let afterAlarm = start.addingTimeInterval(1)
        model.handleLiveReading(.init(deviceID: deviceID, condition: .normal, readings: readings,
                                      measuredAt: afterAlarm, recoveryConfirmed: false), linkedDeviceID: deviceID)
        #expect(model.isAlarmPresented)
        model.handleLiveReading(.init(deviceID: deviceID, condition: .normal, readings: readings,
                                      measuredAt: afterAlarm, recoveryConfirmed: true), linkedDeviceID: deviceID)
        #expect(!model.isAlarmPresented)
    }

    @Test func normalReadingLeavesTheDeveloperPreviewOpen() {
        let output = RecordingAlarmFeedback()
        let model = activePreview(output)
        let deviceID = "DAPUR_A1B2C3"
        model.handleLiveReading(.init(deviceID: deviceID, condition: .normal,
                                      readings: .init(stoveTemperatureC: 60, iaq: 30, presence: false)),
                                linkedDeviceID: deviceID)
        #expect(model.isAlarmPresented)
        #expect(output.requests == [true])
    }

    @Test func liveAlarmRequiresAnActiveAppAndACurrentReadingFromTheLinkedSensor() {
        let output = RecordingAlarmFeedback()
        let model = AlarmPreviewModel(feedback: output)
        let deviceID = "DAPUR_A1B2C3"
        let alarm = SensorReadingsSnapshot(deviceID: deviceID, condition: .alarm)
        model.handleLiveReading(alarm, linkedDeviceID: deviceID)
        #expect(!model.isAlarmPresented)

        model.setApplicationActive(true)
        let rejected = [
            SensorReadingsSnapshot(deviceID: "DAPUR_123456", condition: .alarm),
            SensorReadingsSnapshot(deviceID: deviceID, condition: .alarm, conditionIsValid: false),
            SensorReadingsSnapshot(deviceID: deviceID, condition: .alarm, isStale: true),
            SensorReadingsSnapshot(deviceID: deviceID, condition: .alarm, connection: .offline)
        ]
        for snapshot in rejected {
            model.handleLiveReading(snapshot, linkedDeviceID: deviceID)
            #expect(!model.isAlarmPresented)
        }
        #expect(output.requests.isEmpty)

        model.handleLiveReading(alarm, linkedDeviceID: deviceID)
        #expect(model.isAlarmPresented)
        #expect(output.requests == [true])
    }

    @Test func silenceStopsFeedbackAndResumeRestartsIt() {
        let output = RecordingAlarmFeedback()
        let model = activePreview(output)
        model.snooze(at: start)
        #expect(output.requests == [true, false])
        #expect(model.alarmState.isSnoozed)
        model.resumeAlarm()
        #expect(output.requests == [true, false, true])
        #expect(!model.alarmState.isSnoozed)
    }

    @Test func repeatedUpdatesDoNotStartDuplicatePlayback() {
        let output = RecordingAlarmFeedback()
        let model = activePreview(output)
        model.setApplicationActive(true)
        model.isAlarmPresented = true
        model.isHubDisconnected = true
        model.updateSnoozeDuration(120)
        model.resumeAlarm()
        #expect(output.requests == [true])
    }

    @Test func backgroundStopsBothAndForegroundRestartsActiveAlarm() {
        let output = RecordingAlarmFeedback()
        let model = activePreview(output)
        model.setApplicationActive(false)
        #expect(output.requests == [true, false])
        model.setApplicationActive(true)
        #expect(output.requests == [true, false, true])
    }

    @Test func foregroundDoesNotRestartASnoozedAlarm() {
        let output = RecordingAlarmFeedback()
        let model = activePreview(output)
        model.snooze(at: start)
        model.setApplicationActive(false)
        model.setApplicationActive(true)
        #expect(output.requests == [true, false])
    }

    @Test func expiryRestartsFeedbackOnlyWhileAppIsActive() {
        let output = RecordingAlarmFeedback()
        let model = activePreview(output)
        model.snooze(at: start)
        model.resumeIfExpired(at: start.addingTimeInterval(59))
        #expect(output.requests == [true, false])
        model.setApplicationActive(false)
        model.resumeIfExpired(at: start.addingTimeInterval(60))
        #expect(output.requests == [true, false])
        model.setApplicationActive(true)
        #expect(output.requests == [true, false, true])
    }

    @Test func activeExpiryRestartsFeedback() {
        let output = RecordingAlarmFeedback()
        let model = activePreview(output)
        model.snooze(at: start)
        model.resumeIfExpired(at: start.addingTimeInterval(60))
        #expect(output.requests == [true, false, true])
    }

    @Test func closingPreviewPreventsResumeFromStartingFeedback() {
        let output = RecordingAlarmFeedback()
        let model = activePreview(output)
        model.isAlarmPresented = false
        model.resumeAlarm()
        #expect(output.requests == [true, false])
    }

    @Test(arguments: [AlarmFeedbackFailure.audioUnavailable, .hapticsUnavailable, .audioAndHapticsUnavailable, .interrupted])
    func feedbackFailureIsVisibleAndSilenceStillWorks(_ failure: AlarmFeedbackFailure) {
        let output = RecordingAlarmFeedback()
        let model = activePreview(output)
        output.onFailure?(failure)
        #expect(model.feedbackMessage == failure.message)
        model.snooze(at: start)
        #expect(output.requests == [true, false])
        #expect(model.feedbackMessage == nil)
        model.resumeAlarm()
        #expect(output.requests == [true, false, true])
    }

    @Test func recoveryClearsTheFailureWithoutStartingAnotherLoop() {
        let output = RecordingAlarmFeedback()
        let model = activePreview(output)
        output.onFailure?(.interrupted)
        output.onFailure?(nil)
        #expect(model.feedbackMessage == nil)
        #expect(output.requests == [true])
    }

    @Test func endingPreviewStopsFeedbackBeforeActivityCleanup() async {
        let output = RecordingAlarmFeedback()
        let model = activePreview(output)
        await model.endLiveActivities()
        #expect(!model.isAlarmPresented)
        #expect(output.requests == [true, false])
    }

    @Test func bundledSoundCanBeDecodedAndMatchesHapticLoop() throws {
        let sound = try #require(NSDataAsset(name: AlarmFeedbackConfiguration.soundAssetName))
        let player = try AVAudioPlayer(data: sound.data)
        #expect(abs(player.duration - AlarmFeedbackConfiguration.loopDuration) < 0.001)
        #expect(player.numberOfChannels == 1)
    }

    @Test func snoozeAndResumeSendOnlyTheLinkedPhoneState() {
        var changes: [(String, AlarmActivityAttributes.ContentState)] = []
        let model = AlarmPreviewModel(feedback: RecordingAlarmFeedback()) { deviceID, state in
            changes.append((deviceID, state))
        }
        model.setApplicationActive(true)
        model.handleLiveReading(.init(deviceID: "DAPUR_A1B2C3", condition: .alarm),
                                linkedDeviceID: "DAPUR_A1B2C3")
        model.snooze(at: start)
        #expect(changes.count == 1)
        #expect(changes[0].0 == "DAPUR_A1B2C3")
        #expect(changes[0].1.isSnoozed)
        #expect(changes[0].1.snoozeEndsAt == start.addingTimeInterval(60))
        model.resumeAlarm()
        #expect(changes.count == 2)
        #expect(!changes[1].1.isSnoozed)
        #expect(changes[1].1.snoozeEndsAt == nil)
    }

    @Test func criticalSirenUsesTheAvailableHeadroomWithoutClipping() throws {
        let url = try #require(Bundle.main.url(forResource: "BeforeFireCriticalSiren", withExtension: "caf"))
        let file = try AVAudioFile(forReading: url)
        let duration = Double(file.length) / file.processingFormat.sampleRate
        #expect(abs(duration - 28.8) < 0.001)
        #expect(duration < 30)
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: file.processingFormat,
                                                 frameCapacity: AVAudioFrameCount(file.length)))
        try file.read(into: buffer)
        let channel = try #require(buffer.floatChannelData?[0])
        let samples = UnsafeBufferPointer(start: channel, count: Int(buffer.frameLength))
        let peak = samples.reduce(Float.zero) { max($0, abs($1)) }
        let meanSquare = samples.reduce(Double.zero) { $0 + Double($1) * Double($1) } / Double(samples.count)
        #expect(peak > 0.94 && peak < 0.96)
        #expect(sqrt(meanSquare) > 0.25)
        #expect(AlarmFeedbackConfiguration.audioVolume == 1)
    }

    private func activePreview(_ output: RecordingAlarmFeedback) -> AlarmPreviewModel {
        let model = AlarmPreviewModel(feedback: output)
        model.setApplicationActive(true)
        model.isAlarmPresented = true
        return model
    }
}

@MainActor
private final class RecordingAlarmFeedback: AlarmFeedbackPlaying {
    var onFailure: ((AlarmFeedbackFailure?) -> Void)?
    private(set) var requests: [Bool] = []

    func setPlaying(_ shouldPlay: Bool) {
        requests.append(shouldPlay)
    }
}
