import Foundation
import SwiftUI

/// 夜間せき頻度の目安区分（医学的診断ではなく記録上の頻度目安）
enum CoughIntensityLevel: String, Codable, CaseIterable, Sendable {
    case calm
    case moderate
    case frequent

    /// ローカライズされた目安名称
    var localizedTitle: String {
        switch self {
        case .calm:
            return String(localized: "cough.level.calm")
        case .moderate:
            return String(localized: "cough.level.moderate")
        case .frequent:
            return String(localized: "cough.level.frequent")
        }
    }

    /// 診察・セルフケアに向けた案内メッセージ（非診断表現）
    var localizedGuidance: String {
        switch self {
        case .calm:
            return String(localized: "cough.level.calm.guidance")
        case .moderate:
            return String(localized: "cough.level.moderate.guidance")
        case .frequent:
            return String(localized: "cough.level.frequent.guidance")
        }
    }

    var themeColor: Color {
        switch self {
        case .calm: return .green
        case .moderate: return .orange
        case .frequent: return .red
        }
    }

    var symbolName: String {
        switch self {
        case .calm: return "checkmark.shield.fill"
        case .moderate: return "exclamationmark.triangle.fill"
        case .frequent: return "stethoscope.circle.fill"
        }
    }
}

/// 検出された個別のせき音声イベント
struct CoughAudioEvent: Codable, Equatable, Identifiable, Sendable {
    let id: UUID
    /// 解析対象区間の先頭からの経過秒数
    let startOffsetSeconds: TimeInterval
    /// イベント継続時間（秒）
    let durationSeconds: TimeInterval
    /// ピーク相対音圧 (dBFS相当, -100.0〜0.0)
    let peakDecibels: Double
    /// SoundAnalysis による cough 分類の信頼度 (0.0〜1.0)
    let confidence: Double
    /// 連続せき込み（30秒以内に3回以上）に含まれるイベントか
    let isPartOfBout: Bool

    init(
        id: UUID = UUID(),
        startOffsetSeconds: TimeInterval,
        durationSeconds: TimeInterval,
        peakDecibels: Double,
        confidence: Double,
        isPartOfBout: Bool = false
    ) {
        self.id = id
        self.startOffsetSeconds = startOffsetSeconds
        self.durationSeconds = durationSeconds
        self.peakDecibels = peakDecibels
        self.confidence = min(1.0, max(0.0, confidence))
        self.isPartOfBout = isPartOfBout
    }
}

/// 時間帯別のせき回数集計バケット（診察時の「何時頃に多いか」提示用）
struct HourlyCoughBucket: Equatable, Identifiable, Sendable {
    var id: Int { sequenceIndex }
    let sequenceIndex: Int
    /// 時刻（0〜23時）
    let hour: Int
    /// この時間帯のせき回数
    let count: Int
    /// この時間帯の連続せき込みイベント数
    let boutEventCount: Int

    var hourLabel: String {
        String(format: "%02d:00", hour)
    }
}

/// 音声解析の感度設定
enum AudioSensitivity: String, Codable, CaseIterable, Identifiable, Sendable {
    case low
    case standard
    case high

    var id: String { rawValue }

    var localizedTitle: String {
        switch self {
        case .low:
            return String(localized: "settings.sensitivity.low")
        case .standard:
            return String(localized: "settings.sensitivity.standard")
        case .high:
            return String(localized: "settings.sensitivity.high")
        }
    }

    /// SoundAnalysis の "cough" ラベル最小信頼度しきい値
    var coughConfidenceThreshold: Double {
        switch self {
        case .low: return 0.52
        case .standard: return 0.38
        case .high: return 0.26
        }
    }

    /// 環境ノイズフロアからの最小音圧オフセット (dB)
    var energyGateOffsetDb: Double {
        switch self {
        case .low: return 10.0
        case .standard: return 7.0
        case .high: return 5.0
        }
    }
}

/// 就寝時の室内環境・セルフケア・誘因タグ（前後比較用）
enum CoughCareTag: String, Codable, CaseIterable, Identifiable, Sendable {
    case humidifier
    case airPurifier
    case mask
    case honeyThroatCare
    case elevatedPillow
    case pollenDust
    case coldAirAC
    case postCold

    var id: String { rawValue }

    var localizedTitle: String {
        switch self {
        case .humidifier: return String(localized: "tag.humidifier")
        case .airPurifier: return String(localized: "tag.air_purifier")
        case .mask: return String(localized: "tag.mask")
        case .honeyThroatCare: return String(localized: "tag.honey_throat")
        case .elevatedPillow: return String(localized: "tag.elevated_pillow")
        case .pollenDust: return String(localized: "tag.pollen_dust")
        case .coldAirAC: return String(localized: "tag.cold_air_ac")
        case .postCold: return String(localized: "tag.post_cold")
        }
    }

    var symbolName: String {
        switch self {
        case .humidifier: return "humidity.fill"
        case .airPurifier: return "air.purifier.fill"
        case .mask: return "facemask.fill"
        case .honeyThroatCare: return "drop.fill"
        case .elevatedPillow: return "bed.double.fill"
        case .pollenDust: return "sparkles"
        case .coldAirAC: return "snowflake"
        case .postCold: return "thermometer.medium"
        }
    }
}

/// 割り込みで録音できなかった区間（解析開始からの位置と欠落時間）
struct RecordingGap: Codable, Equatable, Sendable {
    let fileOffsetSeconds: TimeInterval
    let durationSeconds: TimeInterval
}

/// 夜間せき録音セッションの解析結果
struct CoughAudioSession: Codable, Equatable, Identifiable, Sendable {
    let id: UUID
    /// 解析対象区間の開始日時（ディレイ経過後の実時刻）
    let recordedAt: Date
    let durationSeconds: TimeInterval
    let audioFileName: String?
    /// 音声ファイル先頭から解析開始位置までのオフセット秒数（ディレイスキップ時に使用）
    let analysisStartOffsetInFile: TimeInterval
    let events: [CoughAudioEvent]
    /// タイムライン表示用の正規化音量レベル配列 (0.0〜1.0)
    let normalizedLevels: [Double]
    /// 総せき検出回数
    let totalCoughCount: Int
    /// 連続せき込み（30秒以内に3回以上連続）のエピソード回数
    let coughBoutCount: Int
    /// 最もせきが多かった時間帯（0〜23時、せき0回の場合は nil）
    let peakHour: Int?
    let isSimulated: Bool
    /// 就寝時の対策・環境タグ
    var tags: [CoughCareTag]
    /// 起床時の睡眠・のど快適度（1〜5、未入力は nil）
    var morningRating: Int?
    /// 起床時のひとことメモ（痰の有無・鼻水・薬の使用メモ等）
    var note: String
    /// 録音中の割り込み（着信・アラーム等）回数
    var interruptionCount: Int
    /// 割り込みによる録音欠落区間
    var recordingGaps: [RecordingGap]

    enum CodingKeys: String, CodingKey {
        case id, recordedAt, durationSeconds, audioFileName, analysisStartOffsetInFile
        case events, normalizedLevels, totalCoughCount, coughBoutCount, peakHour, isSimulated
        case tags, morningRating, note, interruptionCount, recordingGaps
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        recordedAt = try container.decode(Date.self, forKey: .recordedAt)
        durationSeconds = try container.decode(TimeInterval.self, forKey: .durationSeconds)
        audioFileName = try container.decodeIfPresent(String.self, forKey: .audioFileName)
        analysisStartOffsetInFile = try container.decodeIfPresent(TimeInterval.self, forKey: .analysisStartOffsetInFile) ?? 0
        events = try container.decode([CoughAudioEvent].self, forKey: .events)
        normalizedLevels = try container.decode([Double].self, forKey: .normalizedLevels)
        totalCoughCount = try container.decode(Int.self, forKey: .totalCoughCount)
        coughBoutCount = try container.decodeIfPresent(Int.self, forKey: .coughBoutCount) ?? 0
        peakHour = try container.decodeIfPresent(Int.self, forKey: .peakHour)
        isSimulated = try container.decode(Bool.self, forKey: .isSimulated)
        let rawTagStrings = try container.decodeIfPresent([String].self, forKey: .tags) ?? []
        tags = rawTagStrings.compactMap(CoughCareTag.init(rawValue:))
        morningRating = try container.decodeIfPresent(Int.self, forKey: .morningRating)
        note = try container.decodeIfPresent(String.self, forKey: .note) ?? ""
        interruptionCount = try container.decodeIfPresent(Int.self, forKey: .interruptionCount) ?? 0
        recordingGaps = try container.decodeIfPresent([RecordingGap].self, forKey: .recordingGaps) ?? []
    }

    init(
        id: UUID = UUID(),
        recordedAt: Date = Date(),
        durationSeconds: TimeInterval,
        audioFileName: String? = nil,
        analysisStartOffsetInFile: TimeInterval = 0,
        events: [CoughAudioEvent],
        normalizedLevels: [Double],
        totalCoughCount: Int,
        coughBoutCount: Int,
        peakHour: Int? = nil,
        isSimulated: Bool = false,
        tags: [CoughCareTag] = [],
        morningRating: Int? = nil,
        note: String = "",
        interruptionCount: Int = 0,
        recordingGaps: [RecordingGap] = []
    ) {
        self.id = id
        self.recordedAt = recordedAt
        self.durationSeconds = durationSeconds
        self.audioFileName = audioFileName
        self.analysisStartOffsetInFile = analysisStartOffsetInFile
        self.events = events
        self.normalizedLevels = normalizedLevels
        self.totalCoughCount = totalCoughCount
        self.coughBoutCount = coughBoutCount
        self.peakHour = peakHour
        self.isSimulated = isSimulated
        self.tags = tags
        self.morningRating = morningRating
        self.note = note
        self.interruptionCount = interruptionCount
        self.recordingGaps = recordingGaps
    }

    /// 実録音で1時間未満の短時間セッション判定（1時間換算値の過大表示を防ぐ）
    var isShortRecording: Bool {
        !isSimulated && durationSeconds > 0 && durationSeconds < 3600
    }

    /// 1時間あたりのせき回数（短時間でも内部比較用には算出し、UI表示では isShortRecording を考慮）
    var coughsPerHour: Double {
        guard durationSeconds > 0 else { return 0 }
        let hours = max(durationSeconds / 3600.0, 0.25)
        return Double(totalCoughCount) / hours
    }

    /// 一晩のせき負荷スコア (0〜100、値が大きいほど夜間のせき・連続せき込みが多い)
    var coughScore: Int {
        guard durationSeconds > 0, totalCoughCount > 0 else { return 0 }
        let effectiveRate = isShortRecording ? Double(totalCoughCount) * 2.5 : coughsPerHour * 4.5
        let rateScore = min(65.0, effectiveRate)
        let boutBonus = min(25.0, Double(coughBoutCount) * 8.0)
        let volumeBonus: Double = {
            let maxDb = events.map(\.peakDecibels).max() ?? -60.0
            return maxDb > -22.0 ? 10.0 : (maxDb > -32.0 ? 5.0 : 0.0)
        }()
        return min(100, max(1, Int((rateScore + boutBonus + volumeBonus).rounded())))
    }

    /// 夜間せきの頻度目安レベル（非診断・受診相談の目安）
    var intensityLevel: CoughIntensityLevel {
        if isShortRecording {
            if totalCoughCount >= 8 || coughBoutCount >= 2 {
                return .moderate
            }
            return .calm
        }
        if totalCoughCount >= 25 || coughsPerHour >= 5.0 || coughBoutCount >= 3 {
            return .frequent
        } else if totalCoughCount >= 8 || coughsPerHour >= 1.5 || coughBoutCount >= 1 {
            return .moderate
        } else {
            return .calm
        }
    }

    /// ピーク時間帯の表示文字列（例: "03:00–04:00"）
    var formattedPeakHourRange: String? {
        guard let peakHour else { return nil }
        let nextHour = (peakHour + 1) % 24
        return String(format: "%02d:00–%02d:00", peakHour, nextHour)
    }

    /// 録音開始から終了までの1時間単位バケット配列を生成する
    func hourlyBuckets(calendar: Calendar = .current) -> [HourlyCoughBucket] {
        guard durationSeconds > 0 else { return [] }
        let startComps = calendar.dateComponents([.year, .month, .day, .hour], from: recordedAt)
        guard let startHourFloor = calendar.date(from: startComps) else { return [] }
        let endDate = recordedAt.addingTimeInterval(durationSeconds)

        var buckets: [HourlyCoughBucket] = []
        var cursor = startHourFloor
        var index = 0
        let maxHours = 16 // 最大16時間分で安全にクランプ

        while cursor <= endDate && index < maxHours {
            let nextCursor = calendar.date(byAdding: .hour, value: 1, to: cursor) ?? cursor.addingTimeInterval(3600)
            let hourValue = calendar.component(.hour, from: cursor)

            let matchingEvents = events.filter { event in
                let eventDate = recordedAt.addingTimeInterval(event.startOffsetSeconds)
                return eventDate >= cursor && eventDate < nextCursor
            }
            buckets.append(
                HourlyCoughBucket(
                    sequenceIndex: index,
                    hour: hourValue,
                    count: matchingEvents.count,
                    boutEventCount: matchingEvents.filter(\.isPartOfBout).count
                )
            )
            cursor = nextCursor
            index += 1
        }
        return buckets
    }
}
