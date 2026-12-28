import AVFoundation
import CoreMedia
import Foundation
import os
import SoundAnalysis

/// 音声解析エラー
enum CoughAudioAnalyzerError: LocalizedError {
    case fileOpenFailed(Error)
    case invalidAudioFormat
    case emptyAudioData

    var errorDescription: String? {
        switch self {
        case .fileOpenFailed:
            return String(localized: "error.audio.open_failed")
        case .invalidAudioFormat:
            return String(localized: "error.audio.invalid_format")
        case .emptyAudioData:
            return String(localized: "error.audio.empty_data")
        }
    }
}

/// SoundAnalysis から得られた未統合のせき検出候補
struct RawCoughCandidate: Equatable, Sendable {
    let startOffsetSeconds: TimeInterval
    let durationSeconds: TimeInterval
    let confidence: Double
}

/// Apple 標準 SoundAnalysis（オンデバイス cough 分類）とストリーミング音圧解析を組み合わせた夜間せき解析エンジン
enum CoughAudioAnalyzer {
    private static let logger = Logger(subsystem: "com.naritamasayuki.coughlog", category: "CoughAudioAnalyzer")

    /// 近接するせき検出ウィンドウを1回の咳イベントとして統合する最大間隔（秒）
    static let mergeGapSeconds: TimeInterval = 1.2
    /// 連続せき込み（発作的せき）とみなす最大間隔（秒）
    static let boutMaxIntervalSeconds: TimeInterval = 30.0
    /// 連続せき込みとみなす最小連続回数
    static let boutMinCoughCount: Int = 3

    /// SoundAnalysis 結果を受け取る内部オブザーバ
    private final class StreamCoughObserver: NSObject, SNResultsObserving {
        let baseOffsetSeconds: TimeInterval
        let minimumConfidence: Double
        var detections: [RawCoughCandidate] = []

        init(baseOffsetSeconds: TimeInterval, minimumConfidence: Double) {
            self.baseOffsetSeconds = baseOffsetSeconds
            self.minimumConfidence = minimumConfidence
        }

        func request(_ request: SNRequest, didProduce result: SNResult) {
            guard let classificationResult = result as? SNClassificationResult,
                  let cough = classificationResult.classification(forIdentifier: "cough") else {
                return
            }
            guard cough.confidence >= minimumConfidence else { return }

            let startSec = max(0, baseOffsetSeconds + classificationResult.timeRange.start.seconds)
            let durationSec = max(0.4, classificationResult.timeRange.duration.seconds)
            detections.append(
                RawCoughCandidate(
                    startOffsetSeconds: startSec,
                    durationSeconds: durationSec,
                    confidence: cough.confidence
                )
            )
        }
    }

    /// 音声ファイルURLをチャンク単位でストリーミング解析し、省メモリ（8時間録音でも数MB以下）でせきイベントを抽出する
    static func analyzeFile(
        at url: URL,
        sensitivity: AudioSensitivity = .standard,
        recordedAt: Date = Date(),
        ignoreInitialSeconds: TimeInterval = 0,
        interruptionCount: Int = 0,
        recordingGaps: [RecordingGap] = [],
        calendar: Calendar = .current
    ) throws -> CoughAudioSession {
        let audioFile: AVAudioFile
        do {
            audioFile = try AVAudioFile(forReading: url)
        } catch {
            logger.error("音声ファイルオープン失敗: \(error.localizedDescription)")
            throw CoughAudioAnalyzerError.fileOpenFailed(error)
        }

        let format = audioFile.processingFormat
        let totalFrames = audioFile.length
        guard totalFrames > 0, format.sampleRate > 0 else {
            throw CoughAudioAnalyzerError.emptyAudioData
        }

        // 入眠待ちディレイ分を先頭からスキップ
        let clampedIgnoreSeconds = max(0, ignoreInitialSeconds)
        let skipFrames = AVAudioFramePosition(clampedIgnoreSeconds * format.sampleRate)
        let effectiveStartFrame = min(skipFrames, totalFrames)
        let effectiveSkipSeconds = Double(effectiveStartFrame) / format.sampleRate
        if effectiveStartFrame > 0 {
            audioFile.framePosition = effectiveStartFrame
        }

        let remainingFrames = totalFrames - effectiveStartFrame
        guard remainingFrames > 0 else {
            throw CoughAudioAnalyzerError.emptyAudioData
        }

        // Pass 1: 1秒チャンクでdBFS配列をストリーミング計算（全フレーム保持しないためOOMが発生しない）
        let windowFrameCount = AVAudioFrameCount(max(1, Int(format.sampleRate)))
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: windowFrameCount) else {
            throw CoughAudioAnalyzerError.invalidAudioFormat
        }

        var windowDecibels: [Double] = []
        let estimatedSeconds = Int(Double(remainingFrames) / format.sampleRate) + 1
        windowDecibels.reserveCapacity(estimatedSeconds)
        var processedFrames: AVAudioFramePosition = 0

        while audioFile.framePosition < totalFrames {
            let framesLeft = AVAudioFrameCount(min(AVAudioFramePosition(windowFrameCount), totalFrames - audioFile.framePosition))
            guard framesLeft > 0 else { break }

            do {
                try audioFile.read(into: buffer, frameCount: framesLeft)
            } catch {
                logger.error("音声チャンク読み込み失敗: \(error.localizedDescription)")
                throw CoughAudioAnalyzerError.fileOpenFailed(error)
            }

            let readCount = Int(buffer.frameLength)
            guard readCount > 0, let channelData = buffer.floatChannelData?[0] else {
                break
            }

            var sumSquares: Double = 0
            for i in 0..<readCount {
                let sample = Double(channelData[i])
                sumSquares += sample * sample
            }
            let rms = sqrt(sumSquares / Double(readCount))
            let db = rms > 1e-5 ? max(-100.0, 20.0 * log10(rms)) : -100.0
            windowDecibels.append(db)
            processedFrames += AVAudioFramePosition(readCount)
        }

        let totalDuration = Double(processedFrames) / format.sampleRate

        // Pass 2: 有音候補区間のみを抽出し、Apple 標準 SoundAnalysis (cough) で高速オンデバイス分類
        let activeIntervals = extractActiveIntervals(
            windowDecibels: windowDecibels,
            totalDuration: totalDuration,
            sensitivity: sensitivity
        )

        var rawCandidates: [RawCoughCandidate] = []
        for interval in activeIntervals {
            let startFrameInFile = effectiveStartFrame + AVAudioFramePosition(interval.start * format.sampleRate)
            let endFrameInFile = min(totalFrames, effectiveStartFrame + AVAudioFramePosition(ceil(interval.end * format.sampleRate)))
            guard endFrameInFile > startFrameInFile else { continue }

            do {
                let request = try SNClassifySoundRequest(classifierIdentifier: .version1)
                request.windowDuration = CMTime(seconds: 1.5, preferredTimescale: Int32(max(1, Int(format.sampleRate))))
                request.overlapFactor = 0.5

                let streamAnalyzer = SNAudioStreamAnalyzer(format: format)
                let observer = StreamCoughObserver(
                    baseOffsetSeconds: interval.start,
                    minimumConfidence: sensitivity.coughConfidenceThreshold
                )
                try streamAnalyzer.add(request, withObserver: observer)

                audioFile.framePosition = startFrameInFile
                var relativeFramePos: AVAudioFramePosition = 0

                while audioFile.framePosition < endFrameInFile {
                    let framesToRead = AVAudioFrameCount(
                        min(AVAudioFramePosition(windowFrameCount), endFrameInFile - audioFile.framePosition)
                    )
                    guard framesToRead > 0 else { break }
                    try audioFile.read(into: buffer, frameCount: framesToRead)
                    guard buffer.frameLength > 0 else { break }
                    streamAnalyzer.analyze(buffer, atAudioFramePosition: relativeFramePos)
                    relativeFramePos += AVAudioFramePosition(buffer.frameLength)
                }

                streamAnalyzer.completeAnalysis()
                rawCandidates.append(contentsOf: observer.detections)
            } catch {
                logger.warning("SoundAnalysis 区間分類スキップ: \(error.localizedDescription)")
            }
        }

        let effectiveRecordedAt = recordedAt.addingTimeInterval(effectiveSkipSeconds)
        return buildSession(
            fromRawCandidates: rawCandidates,
            windowDecibels: windowDecibels,
            totalDuration: totalDuration,
            sensitivity: sensitivity,
            audioFileName: url.lastPathComponent,
            analysisStartOffsetInFile: effectiveSkipSeconds,
            recordedAt: effectiveRecordedAt,
            isSimulated: false,
            interruptionCount: interruptionCount,
            recordingGaps: recordingGaps,
            calendar: calendar
        )
    }

    /// 環境ノイズフロアから SoundAnalysis にかけるべき有音候補区間（前後パディング付き）を抽出する
    static func extractActiveIntervals(
        windowDecibels: [Double],
        totalDuration: TimeInterval,
        sensitivity: AudioSensitivity
    ) -> [(start: TimeInterval, end: TimeInterval)] {
        guard !windowDecibels.isEmpty, totalDuration > 0 else { return [] }

        let sortedDb = windowDecibels.sorted()
        let floorIdx = max(0, min(sortedDb.count - 1, Int(Double(sortedDb.count) * 0.2)))
        let noiseFloorDb = sortedDb[floorIdx]
        let gateThresholdDb = max(-54.0, noiseFloorDb + sensitivity.energyGateOffsetDb)

        var intervals: [(start: TimeInterval, end: TimeInterval)] = []
        for (sec, db) in windowDecibels.enumerated() where db >= gateThresholdDb {
            let paddedStart = max(0, TimeInterval(sec) - 1.5)
            let paddedEnd = min(totalDuration, TimeInterval(sec + 1) + 1.5)
            if let last = intervals.last, paddedStart - last.end <= 2.0 {
                intervals[intervals.count - 1] = (start: last.start, end: max(last.end, paddedEnd))
            } else {
                intervals.append((start: paddedStart, end: paddedEnd))
            }
        }
        return intervals
    }

    /// 未統合のせき候補配列と1秒dBFS配列から、統合イベント・連続せき込み・時間帯ピークを含むセッション結果を構築する（純粋関数）
    static func buildSession(
        fromRawCandidates rawCandidates: [RawCoughCandidate],
        windowDecibels: [Double],
        totalDuration: TimeInterval,
        sensitivity: AudioSensitivity = .standard,
        audioFileName: String? = nil,
        analysisStartOffsetInFile: TimeInterval = 0,
        recordedAt: Date = Date(),
        isSimulated: Bool = false,
        interruptionCount: Int = 0,
        recordingGaps: [RecordingGap] = [],
        calendar: Calendar = .current
    ) -> CoughAudioSession {
        guard !windowDecibels.isEmpty, totalDuration > 0 else {
            return CoughAudioSession(
                recordedAt: recordedAt,
                durationSeconds: 0,
                audioFileName: audioFileName,
                analysisStartOffsetInFile: analysisStartOffsetInFile,
                events: [],
                normalizedLevels: [],
                totalCoughCount: 0,
                coughBoutCount: 0,
                peakHour: nil,
                isSimulated: isSimulated,
                interruptionCount: interruptionCount,
                recordingGaps: recordingGaps
            )
        }

        // 信頼度しきい値フィルタ & 時系列ソート
        let validCandidates = rawCandidates
            .filter { $0.confidence >= sensitivity.coughConfidenceThreshold && $0.startOffsetSeconds < totalDuration }
            .sorted { $0.startOffsetSeconds < $1.startOffsetSeconds }

        // 1. 近接ウィンドウ（1.2秒以内）を単一のせきイベントに統合
        struct MergedCandidate {
            var start: TimeInterval
            var end: TimeInterval
            var maxConfidence: Double
        }

        var merged: [MergedCandidate] = []
        for candidate in validCandidates {
            let candidateEnd = min(totalDuration, candidate.startOffsetSeconds + max(0.5, candidate.durationSeconds))
            if let last = merged.last, candidate.startOffsetSeconds - last.end <= mergeGapSeconds {
                // ただし1つのイベントが長くなりすぎないよう最大4秒で区切る（連続せきの回数カウントを維持）
                if candidateEnd - last.start <= 3.5 {
                    merged[merged.count - 1].end = max(last.end, candidateEnd)
                    merged[merged.count - 1].maxConfidence = max(last.maxConfidence, candidate.confidence)
                } else {
                    merged.append(
                        MergedCandidate(
                            start: max(last.end, candidate.startOffsetSeconds),
                            end: max(last.end + 0.6, candidateEnd),
                            maxConfidence: candidate.confidence
                        )
                    )
                }
            } else {
                merged.append(
                    MergedCandidate(
                        start: candidate.startOffsetSeconds,
                        end: candidateEnd,
                        maxConfidence: candidate.confidence
                    )
                )
            }
        }

        // 2. 連続せき込み（30秒以内に3回以上連続するクラスター）の判定
        var isBoutFlags = Array(repeating: false, count: merged.count)
        var boutEpisodeCount = 0
        var clusterStartIdx = 0

        while clusterStartIdx < merged.count {
            var clusterEndIdx = clusterStartIdx
            while clusterEndIdx + 1 < merged.count,
                  merged[clusterEndIdx + 1].start - merged[clusterEndIdx].end <= boutMaxIntervalSeconds {
                clusterEndIdx += 1
            }
            let clusterCount = clusterEndIdx - clusterStartIdx + 1
            if clusterCount >= boutMinCoughCount {
                boutEpisodeCount += 1
                for idx in clusterStartIdx...clusterEndIdx {
                    isBoutFlags[idx] = true
                }
            }
            clusterStartIdx = clusterEndIdx + 1
        }

        // 3. 各イベントのピーク dB を windowDecibels から算出
        var events: [CoughAudioEvent] = []
        events.reserveCapacity(merged.count)
        for (idx, item) in merged.enumerated() {
            let startSecIdx = max(0, min(windowDecibels.count - 1, Int(floor(item.start))))
            let endSecIdx = max(startSecIdx, min(windowDecibels.count - 1, Int(ceil(item.end))))
            let peakDb = windowDecibels[startSecIdx...endSecIdx].max() ?? -40.0
            events.append(
                CoughAudioEvent(
                    startOffsetSeconds: item.start,
                    durationSeconds: max(0.5, item.end - item.start),
                    peakDecibels: peakDb,
                    confidence: item.maxConfidence,
                    isPartOfBout: isBoutFlags[idx]
                )
            )
        }

        // 4. 時間帯別（0〜23時）の最頻出ピーク時間を算出
        let peakHour: Int? = {
            guard !events.isEmpty else { return nil }
            var hourCounts: [Int: Int] = [:]
            var firstSeenOrder: [Int: Int] = [:]
            for (idx, event) in events.enumerated() {
                let eventDate = recordedAt.addingTimeInterval(event.startOffsetSeconds)
                let hour = calendar.component(.hour, from: eventDate)
                hourCounts[hour, default: 0] += 1
                if firstSeenOrder[hour] == nil {
                    firstSeenOrder[hour] = idx
                }
            }
            return hourCounts.max { lhs, rhs in
                if lhs.value == rhs.value {
                    return (firstSeenOrder[lhs.key] ?? 0) > (firstSeenOrder[rhs.key] ?? 0)
                }
                return lhs.value < rhs.value
            }?.key
        }()

        // 5. UI タイムライン描画用に最大120バーへ正規化ダウンサンプリング
        let normalizedLevels = downsampleNormalizedLevels(windowDecibels: windowDecibels, maxBars: 120)

        return CoughAudioSession(
            recordedAt: recordedAt,
            durationSeconds: totalDuration,
            audioFileName: audioFileName,
            analysisStartOffsetInFile: analysisStartOffsetInFile,
            events: events,
            normalizedLevels: normalizedLevels,
            totalCoughCount: events.count,
            coughBoutCount: boutEpisodeCount,
            peakHour: peakHour,
            isSimulated: isSimulated,
            interruptionCount: interruptionCount,
            recordingGaps: recordingGaps
        )
    }

    /// 1秒単位の dBFS 配列を最大 maxBars 本の 0.0〜1.0 正規化レベルへ圧縮する
    static func downsampleNormalizedLevels(windowDecibels: [Double], maxBars: Int = 120) -> [Double] {
        guard !windowDecibels.isEmpty, maxBars > 0 else { return [] }
        let bucketSize = max(1, Int(ceil(Double(windowDecibels.count) / Double(maxBars))))
        var bars: [Double] = []
        bars.reserveCapacity(min(maxBars, windowDecibels.count))

        var index = 0
        while index < windowDecibels.count {
            let end = min(windowDecibels.count, index + bucketSize)
            let peakDb = windowDecibels[index..<end].max() ?? -100.0
            // -65dB〜-5dB を 0.0〜1.0 にマッピング
            let normalized = min(1.0, max(0.02, (peakDb + 65.0) / 60.0))
            bars.append(normalized)
            index = end
        }
        return bars
    }

    /// 実録音ができない日中でも医師向けレポートや時間帯グラフを確認できるデモセッションを生成する（履歴には保存しない）
    static func makeSimulatedSession(
        now: Date = Date(),
        tags: [CoughCareTag] = [.humidifier],
        calendar: Calendar = .current
    ) -> CoughAudioSession {
        // 昨夜 23:30 〜 今朝 06:30（7時間 = 25,200秒）のリアルな夜間せき推移を生成
        let baseDay = calendar.date(byAdding: .day, value: -1, to: now) ?? now
        let startDate = calendar.date(bySettingHour: 23, minute: 30, second: 0, of: baseDay) ?? now.addingTimeInterval(-25200)
        let duration: TimeInterval = 7 * 3600

        // 深夜3時台（開始から3.5〜4.5時間後）に連続せき込みが集中する典型的パターン
        let sampleOffsets: [(offset: TimeInterval, confidence: Double)] = [
            (1800, 0.74),   // 00:00 単発
            (4200, 0.68),   // 00:40 単発
            (12900, 0.86),  // 03:05 連続せき1
            (12912, 0.91),  // 03:05 連続せき2
            (12925, 0.84),  // 03:05 連続せき3
            (12941, 0.79),  // 03:05 連続せき4
            (14400, 0.82),  // 03:30 単発
            (15100, 0.88),  // 03:41 連続せき1
            (15115, 0.85),  // 03:41 連続せき2
            (15129, 0.77),  // 03:42 連続せき3
            (18600, 0.72),  // 04:40 単発
            (23100, 0.76)   // 05:55 起床前
        ]

        var decibels = Array(repeating: -58.0, count: Int(duration))
        for item in sampleOffsets {
            let idx = Int(item.offset)
            if idx < decibels.count {
                decibels[idx] = -18.0
            }
        }

        let candidates = sampleOffsets.map {
            RawCoughCandidate(startOffsetSeconds: $0.offset, durationSeconds: 1.1, confidence: $0.confidence)
        }

        var session = buildSession(
            fromRawCandidates: candidates,
            windowDecibels: decibels,
            totalDuration: duration,
            sensitivity: .standard,
            audioFileName: nil,
            analysisStartOffsetInFile: 0,
            recordedAt: startDate,
            isSimulated: true,
            calendar: calendar
        )
        session.tags = tags
        return session
    }
}
