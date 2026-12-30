// Copyright (c) 2026 Vineet Bhatt
//
// The screen-analysis rate: clamping, the interval given to ScreenCaptureKit, and the stream
// configuration the controller builds with it. Real tests of pure logic: nothing is faked, and no
// stream is started, so no screen source or permission is involved. That a running stream takes
// a new rate (`SCStream.updateConfiguration`) is not covered here.
import CoreMedia
import CoreVideo
import ScreenCaptureKit
import XCTest
@testable import NexusCapture

final class ScreenAnalysisRateTests: XCTestCase {
    func testTheStandardRateIsTwoFramesPerSecondAsBefore() {
        XCTAssertEqual(ScreenAnalysisRate.standard, .twoPerSecond)
        XCTAssertEqual(ScreenAnalysisRate.standard.framesPerSecond, 2)
        // The interval the controller used before the rate could be chosen.
        XCTAssertEqual(ScreenAnalysisRate.standard.minimumFrameInterval, CMTime(value: 1, timescale: 2))
    }

    func testTheOfferedRatesRunFromTheSlowest() {
        XCTAssertEqual(ScreenAnalysisRate.allCases.map(\.framesPerSecond), [0.5, 1, 2])
    }

    func testANumberIsClampedToTheNearestOfferedRate() {
        let cases: [(Double, ScreenAnalysisRate)] = [
            (2, .twoPerSecond),
            (1, .onePerSecond),
            (0.5, .onePerTwoSeconds),
            (60, .twoPerSecond),
            (2.0001, .twoPerSecond),
            (1.6, .twoPerSecond),
            (1.4, .onePerSecond),
            (0.8, .onePerSecond),
            (0.6, .onePerTwoSeconds),
            (0.4999, .onePerTwoSeconds),
            (0.1, .onePerTwoSeconds),
            (0, .onePerTwoSeconds),
            (-3, .onePerTwoSeconds),
            (.infinity, .twoPerSecond),
            (-.infinity, .onePerTwoSeconds),
        ]
        for (value, expected) in cases {
            XCTAssertEqual(ScreenAnalysisRate(clamping: value), expected, "\(value)")
        }
    }

    func testATieGoesToTheSlowerRate() {
        XCTAssertEqual(ScreenAnalysisRate(clamping: 0.75), .onePerTwoSeconds)
        XCTAssertEqual(ScreenAnalysisRate(clamping: 1.5), .onePerSecond)
    }

    func testNotANumberGivesTheStandardRate() {
        XCTAssertEqual(ScreenAnalysisRate(clamping: .nan), .standard)
        XCTAssertEqual(ScreenAnalysisRate(clamping: -.nan), .standard)
    }

    func testEachRateGivesScreenCaptureKitItsInterval() {
        XCTAssertEqual(ScreenAnalysisRate.onePerTwoSeconds.minimumFrameInterval, CMTime(value: 2, timescale: 1))
        XCTAssertEqual(ScreenAnalysisRate.onePerSecond.minimumFrameInterval, CMTime(value: 1, timescale: 1))
        XCTAssertEqual(ScreenAnalysisRate.twoPerSecond.minimumFrameInterval, CMTime(value: 1, timescale: 2))
        for rate in ScreenAnalysisRate.allCases {
            XCTAssertEqual(rate.minimumFrameInterval.seconds, 1 / rate.framesPerSecond, accuracy: 1e-9, "\(rate)")
        }
    }

    // MARK: The stream configuration

    func testTheConfigurationCarriesTheRateAndTheUnchangedSettings() throws {
        for rate in ScreenAnalysisRate.allCases {
            let configuration = try XCTUnwrap(ScreenStreamSettings.configuration(
                contentSize: CGSize(width: 1440, height: 900), pointPixelScale: 2, rate: rate, capturesAudio: false
            ))
            XCTAssertEqual(configuration.minimumFrameInterval, rate.minimumFrameInterval, "\(rate)")
            // 1440 × 900 points at 2× is 2880 × 1800 pixels, scaled to 2560 on the longer side.
            XCTAssertEqual(configuration.width, 2560)
            XCTAssertEqual(configuration.height, 1600)
            XCTAssertEqual(configuration.pixelFormat, kCVPixelFormatType_32BGRA)
            XCTAssertEqual(configuration.queueDepth, 3)
            XCTAssertFalse(configuration.showsCursor)
            XCTAssertFalse(configuration.capturesAudio)
            XCTAssertTrue(configuration.excludesCurrentProcessAudio)
            XCTAssertEqual(configuration.sampleRate, 16_000)
            XCTAssertEqual(configuration.channelCount, 1)
        }
    }

    func testTheFrameKeepsTheSourcesScaleWhenItFitsAndHasEvenSides() throws {
        let small = try XCTUnwrap(ScreenStreamSettings.configuration(
            contentSize: CGSize(width: 801, height: 601), pointPixelScale: 1, rate: .standard, capturesAudio: true
        ))
        XCTAssertEqual(small.width, 800)
        XCTAssertEqual(small.height, 600)
        XCTAssertTrue(small.capturesAudio)
        let sliver = try XCTUnwrap(ScreenStreamSettings.configuration(
            contentSize: CGSize(width: 1, height: 1), pointPixelScale: 1, rate: .standard, capturesAudio: false
        ))
        XCTAssertEqual(sliver.width, 2)
        XCTAssertEqual(sliver.height, 2)
    }

    func testASourceWithNoVisibleAreaGetsNoConfiguration() {
        let sizes = [CGSize(width: 0, height: 900), CGSize(width: 1440, height: 0), CGSize(width: -1, height: 10),
                     CGSize(width: CGFloat.nan, height: 10)]
        for size in sizes {
            XCTAssertNil(ScreenStreamSettings.configuration(contentSize: size, pointPixelScale: 2, rate: .standard,
                                                            capturesAudio: false), "\(size)")
        }
    }

    // MARK: The controller

    @MainActor
    func testTheControllerBuildsItsStreamWithTheChosenRate() throws {
        let capture = CaptureController()
        XCTAssertEqual(capture.screenAnalysisRate, .standard, "A new controller must keep the old rate")
        let size = CGSize(width: 1280, height: 720)
        let before = try XCTUnwrap(capture.streamConfiguration(contentSize: size, pointPixelScale: 2,
                                                                capturesAudio: false))
        XCTAssertEqual(before.minimumFrameInterval, CMTime(value: 1, timescale: 2))

        capture.screenAnalysisRate = .onePerTwoSeconds
        let after = try XCTUnwrap(capture.streamConfiguration(contentSize: size, pointPixelScale: 2,
                                                               capturesAudio: false))
        XCTAssertEqual(after.minimumFrameInterval, CMTime(value: 2, timescale: 1))
        XCTAssertEqual(capture.status, "Capture is off.", "Changing the rate with nothing shared reported something")
        XCTAssertFalse(capture.isScreenActive)
    }
}
