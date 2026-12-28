import Foundation
import SwiftUI

/// せきが続いている期間の区分（日本呼吸器学会等の一般的な咳嗽期間区分を参考にした受診整理項目）
enum CoughDurationCategory: String, Codable, CaseIterable, Identifiable, Sendable {
    /// 3週間未満（急性期の目安）
    case underThreeWeeks
    /// 3〜8週間未満（遷延期の目安）
    case threeToEightWeeks
    /// 8週間以上（慢性期の目安）
    case overEightWeeks

    var id: String { rawValue }

    var localizedTitle: String {
        switch self {
        case .underThreeWeeks:
            return String(localized: "screening.duration.under_3w")
        case .threeToEightWeeks:
            return String(localized: "screening.duration.3_to_8w")
        case .overEightWeeks:
            return String(localized: "screening.duration.over_8w")
        }
    }

    var baseWeight: Int {
        switch self {
        case .underThreeWeeks: return 0
        case .threeToEightWeeks: return 2
        case .overEightWeeks: return 4
        }
    }
}

/// せきが出やすい時間帯パターン
enum CoughTimingPattern: String, Codable, CaseIterable, Identifiable, Sendable {
    /// 深夜〜明け方（0時〜6時頃）に特に出やすい
    case lateNightToDawn
    /// 就寝直後・布団に入った時や起床時に出やすい
    case bedtimeOrWakeup
    /// 主に日中、または時間帯の偏りなし
    case daytimeOrNoPattern

    var id: String { rawValue }

    var localizedTitle: String {
        switch self {
        case .lateNightToDawn:
            return String(localized: "screening.timing.late_night_dawn")
        case .bedtimeOrWakeup:
            return String(localized: "screening.timing.bedtime_wakeup")
        case .daytimeOrNoPattern:
            return String(localized: "screening.timing.daytime_none")
        }
    }

    var weight: Int {
        switch self {
        case .lateNightToDawn: return 2
        case .bedtimeOrWakeup: return 1
        case .daytimeOrNoPattern: return 0
        }
    }
}

/// 診察時に医師へ伝えると役立つ「せきの特徴・誘因」チェック項目（オリジナル整理項目）
enum CoughTriggerType: String, Codable, CaseIterable, Identifiable, Sendable {
    /// 痰がほとんど絡まない乾いた咳（コンコン）が中心
    case dryCough
    /// 風邪や発熱が治まったあとも咳だけが長引いている
    case lingeringAfterCold
    /// エアコンの風・冷たい空気・室内外の温度差で咳が出る
    case coldAirOrTempChange
    /// 会話・電話・笑ったとき・運動時に咳き込みやすい
    case talkingOrExercise
    /// 花粉・黄砂・ハウスダスト・季節の変わり目に悪化しやすい
    case seasonalOrAllergen
    /// 夜間の咳で目が覚める・眠りにくいことがある
    case wakesUpAtNight

    var id: String { rawValue }

    var localizedTitle: String {
        switch self {
        case .dryCough:
            return String(localized: "screening.trigger.dry_cough")
        case .lingeringAfterCold:
            return String(localized: "screening.trigger.after_cold")
        case .coldAirOrTempChange:
            return String(localized: "screening.trigger.cold_air")
        case .talkingOrExercise:
            return String(localized: "screening.trigger.talking_exercise")
        case .seasonalOrAllergen:
            return String(localized: "screening.trigger.seasonal_allergen")
        case .wakesUpAtNight:
            return String(localized: "screening.trigger.wakes_at_night")
        }
    }
}

/// 早めの医療機関受診が推奨される要注意サイン（レッドフラッグ項目）
enum CoughRedFlagType: String, Codable, CaseIterable, Identifiable, Sendable {
    /// 息苦しさ・呼吸のしづらさ・横になると苦しい感覚がある
    case shortnessOfBreath
    /// 呼吸時にゼーゼー・ヒューヒューという音（喘鳴）がする
    case wheezingSound
    /// 高熱・血が混じる痰・強い胸の痛みや体重減少がある
    case feverBloodOrChestPain

    var id: String { rawValue }

    var localizedTitle: String {
        switch self {
        case .shortnessOfBreath:
            return String(localized: "screening.redflag.dyspnea")
        case .wheezingSound:
            return String(localized: "screening.redflag.wheezing")
        case .feverBloodOrChestPain:
            return String(localized: "screening.redflag.fever_blood_pain")
        }
    }
}

/// 受診相談の目安レベル（診断ではなく医療機関相談の優先度ガイド）
enum ConsultationUrgencyLevel: String, Codable, CaseIterable, Sendable {
    /// 夜間録音ログで経過を記録しつつセルフケア・必要時受診
    case selfCareObservation
    /// 呼吸器内科・内科等への受診相談を検討（録音・PDF持参推奨）
    case considerConsultation
    /// セルフケアで様子を見ず、早めの医療機関受診を推奨
    case promptMedicalVisit

    var localizedTitle: String {
        switch self {
        case .selfCareObservation:
            return String(localized: "screening.urgency.observation.title")
        case .considerConsultation:
            return String(localized: "screening.urgency.consider.title")
        case .promptMedicalVisit:
            return String(localized: "screening.urgency.prompt.title")
        }
    }

    var localizedRecommendation: String {
        switch self {
        case .selfCareObservation:
            return String(localized: "screening.urgency.observation.desc")
        case .considerConsultation:
            return String(localized: "screening.urgency.consider.desc")
        case .promptMedicalVisit:
            return String(localized: "screening.urgency.prompt.desc")
        }
    }

    var themeColor: Color {
        switch self {
        case .selfCareObservation: return .green
        case .considerConsultation: return .orange
        case .promptMedicalVisit: return .red
        }
    }

    var symbolName: String {
        switch self {
        case .selfCareObservation: return "checkmark.shield.fill"
        case .considerConsultation: return "stethoscope"
        case .promptMedicalVisit: return "cross.case.fill"
        }
    }
}

/// せき傾向セルフチェックの保存レコード
struct CoughScreeningResult: Codable, Equatable, Identifiable, Sendable {
    let id: UUID
    let date: Date
    let durationCategory: CoughDurationCategory
    let timingPattern: CoughTimingPattern
    let triggers: [CoughTriggerType]
    let redFlags: [CoughRedFlagType]
    /// 整理スコア（0〜12点）
    let symptomScore: Int
    let urgencyLevel: ConsultationUrgencyLevel

    enum CodingKeys: String, CodingKey {
        case id, date, durationCategory, timingPattern, triggers, redFlags, symptomScore, urgencyLevel
    }

    init(
        id: UUID = UUID(),
        date: Date = Date(),
        durationCategory: CoughDurationCategory,
        timingPattern: CoughTimingPattern,
        triggers: [CoughTriggerType],
        redFlags: [CoughRedFlagType],
        symptomScore: Int,
        urgencyLevel: ConsultationUrgencyLevel
    ) {
        self.id = id
        self.date = date
        self.durationCategory = durationCategory
        self.timingPattern = timingPattern
        self.triggers = triggers
        self.redFlags = redFlags
        self.symptomScore = symptomScore
        self.urgencyLevel = urgencyLevel
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        date = try container.decode(Date.self, forKey: .date)
        durationCategory = try container.decode(CoughDurationCategory.self, forKey: .durationCategory)
        timingPattern = try container.decode(CoughTimingPattern.self, forKey: .timingPattern)
        let rawTriggers = try container.decodeIfPresent([String].self, forKey: .triggers) ?? []
        triggers = rawTriggers.compactMap(CoughTriggerType.init(rawValue:))
        let rawFlags = try container.decodeIfPresent([String].self, forKey: .redFlags) ?? []
        redFlags = rawFlags.compactMap(CoughRedFlagType.init(rawValue:))
        symptomScore = try container.decode(Int.self, forKey: .symptomScore)
        urgencyLevel = try container.decode(ConsultationUrgencyLevel.self, forKey: .urgencyLevel)
    }
}
