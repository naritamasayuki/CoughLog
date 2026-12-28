import AVFoundation
import XCTest
@testable import CoughLog

final class CoughAudioAnalyzerTests: XCTestCase {
    func testMergesOverlappingWindowsAndDetectsCoughBouts() {
        let decibels = Array(repeating: -55.0, count: 600)
        // 0.4秒差の2候補は1回の咳に統合され、10秒間隔の3連発は1回の連続せき込み（Bout）になる
        let rawCandidates: [RawCoughCandidate] = [
            RawCoughCandidate(startOffsetSeconds: 60.0, durationSeconds: 0.8, confidence: 0.72),
            RawCoughCandidate(startOffsetSeconds: 60.5, durationSeconds: 0.8, confidence: 0.85),
            RawCoughCandidate(startOffsetSeconds: 72.0, durationSeconds: 1.0, confidence: 0.78),
            RawCoughCandidate(startOffsetSeconds: 85.0, durationSeconds: 1.0, confidence: 0.81),
            // 200秒後の単発咳（Bout には含まれない）
            RawCoughCandidate(startOffsetSeconds: 300.0, durationSeconds: 0.9, confidence: 0.66)
        ]

        let session = CoughAudioAnalyzer.buildSession(
            fromRawCandidates: rawCandidates,
            windowDecibels: decibels,
            totalDuration: 600,
            sensitivity: .standard
        )

        XCTAssertEqual(session.totalCoughCount, 4)
        XCTAssertEqual(session.coughBoutCount, 1)
        XCTAssertEqual(session.events.filter(\.isPartOfBout).count, 3)
        XCTAssertFalse(session.events.last?.isPartOfBout ?? true)
        XCTAssertEqual(session.events.first?.confidence ?? 0, 0.85, accuracy: 0.001)
    }

    func testPeakHourAndHourlyBucketsAcrossMidnight() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 9 * 3600)!
        let start = calendar.date(from: DateComponents(year: 2026, month: 12, day: 27, hour: 23, minute: 30))!
        let duration: TimeInterval = 6 * 3600 // 23:30 〜 05:30

        // 03時台（開始から3.5〜4.5時間後 = 12,600〜16,200秒）に4回集中させる
        let rawCandidates: [RawCoughCandidate] = [
            RawCoughCandidate(startOffsetSeconds: 600, durationSeconds: 1.0, confidence: 0.70),   // 23:40
            RawCoughCandidate(startOffsetSeconds: 13000, durationSeconds: 1.0, confidence: 0.80), // 03:06
            RawCoughCandidate(startOffsetSeconds: 13500, durationSeconds: 1.0, confidence: 0.82), // 03:15
            RawCoughCandidate(startOffsetSeconds: 14000, durationSeconds: 1.0, confidence: 0.79), // 03:23
            RawCoughCandidate(startOffsetSeconds: 15000, durationSeconds: 1.0, confidence: 0.88)  // 03:40
        ]

        let decibels = Array(repeating: -52.0, count: Int(duration))
        let session = CoughAudioAnalyzer.buildSession(
            fromRawCandidates: rawCandidates,
            windowDecibels: decibels,
            totalDuration: duration,
            recordedAt: start,
            calendar: calendar
        )

        XCTAssertEqual(session.peakHour, 3)
        XCTAssertEqual(session.formattedPeakHourRange, "03:00–04:00")

        let buckets = session.hourlyBuckets(calendar: calendar)
        let bucket3AM = buckets.first { $0.hour == 3 }
        XCTAssertEqual(bucket3AM?.count, 4)
    }

    func testEightHourOvernightSessionDownsamplesCleanly() {
        // 8時間（28,800秒）相当のデータでも低メモリ・120バー以下に圧縮されることを検証
        let eightHoursSeconds = 28_800
        let decibels = Array(repeating: -56.0, count: eightHoursSeconds)
        let candidates = (0..<30).map { idx in
            RawCoughCandidate(
                startOffsetSeconds: TimeInterval(idx * 900 + 120),
                durationSeconds: 1.0,
                confidence: 0.75
            )
        }

        let session = CoughAudioAnalyzer.buildSession(
            fromRawCandidates: candidates,
            windowDecibels: decibels,
            totalDuration: TimeInterval(eightHoursSeconds)
        )

        XCTAssertEqual(session.totalCoughCount, 30)
        XCTAssertLessThanOrEqual(session.normalizedLevels.count, 120)
        XCTAssertFalse(session.isShortRecording)
        XCTAssertEqual(session.intensityLevel, .frequent)
    }

    func testShortRecordingPreventsFrequentOverExtrapolation() {
        let decibels = Array(repeating: -50.0, count: 300) // 5分間のみ
        let candidates = [
            RawCoughCandidate(startOffsetSeconds: 30, durationSeconds: 1.0, confidence: 0.8),
            RawCoughCandidate(startOffsetSeconds: 120, durationSeconds: 1.0, confidence: 0.8)
        ]

        let session = CoughAudioAnalyzer.buildSession(
            fromRawCandidates: candidates,
            windowDecibels: decibels,
            totalDuration: 300,
            isSimulated: false
        )

        XCTAssertTrue(session.isShortRecording)
        // 5分で2回（単純換算24回/時）でも短時間録音では .frequent に誤判定しない
        XCTAssertEqual(session.intensityLevel, .calm)
    }

    func testStreamingAnalyzeFileSkipsInitialDelaySeconds() throws {
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("test_cough_stream_\(UUID().uuidString).wav")
        defer { try? FileManager.default.removeItem(at: tempURL) }

        let sampleRate = 16_000.0
        let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)!

        // スコープを抜けて AVAudioFile をクローズ・ヘッダーフラッシュさせてから読み込む
        do {
            let file = try AVAudioFile(forWriting: tempURL, settings: format.settings)
            let totalFrames = AVAudioFrameCount(12 * Int(sampleRate))
            let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: totalFrames)!
            buffer.frameLength = totalFrames
            for i in 0..<Int(totalFrames) {
                buffer.floatChannelData![0][i] = 0.001
            }
            try file.write(from: buffer)
        }

        let session = try CoughAudioAnalyzer.analyzeFile(
            at: tempURL,
            sensitivity: .standard,
            ignoreInitialSeconds: 5.0
        )

        XCTAssertEqual(session.durationSeconds, 7.0, accuracy: 0.1)
        XCTAssertEqual(session.analysisStartOffsetInFile, 5.0, accuracy: 0.1)
    }
}
