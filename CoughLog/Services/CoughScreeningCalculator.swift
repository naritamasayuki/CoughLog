import Foundation

/// せき傾向セルフチェック（受診準備メモ・非医療オリジナル項目）の集計ロジック
enum CoughScreeningCalculator {
    /// 最大スコア（期間4点＋時間帯2点＋誘因6点 = 12点）
    static let maxSymptomScore = 12

    /// ユーザーの選択内容から整理スコアおよび受診相談目安レベルを算出する
    static func evaluate(
        durationCategory: CoughDurationCategory,
        timingPattern: CoughTimingPattern,
        triggers: Set<CoughTriggerType>,
        redFlags: Set<CoughRedFlagType>,
        date: Date = Date()
    ) -> CoughScreeningResult {
        let orderedTriggers = CoughTriggerType.allCases.filter { triggers.contains($0) }
        let orderedRedFlags = CoughRedFlagType.allCases.filter { redFlags.contains($0) }

        let score = min(
            maxSymptomScore,
            durationCategory.baseWeight + timingPattern.weight + orderedTriggers.count
        )

        let urgency: ConsultationUrgencyLevel
        if !orderedRedFlags.isEmpty || durationCategory == .overEightWeeks {
            // 要注意サイン（息苦しさ・喘鳴・高熱/血痰等）がある場合、または8週間以上長引く慢性期は早めの医療機関受診を案内
            urgency = .promptMedicalVisit
        } else if durationCategory == .threeToEightWeeks
                    || triggers.contains(.wakesUpAtNight)
                    || score >= 5 {
            // 3週間以上の遷延期、夜間中途覚醒あり、または複数誘因該当時は呼吸器内科等への受診相談を検討
            urgency = .considerConsultation
        } else {
            urgency = .selfCareObservation
        }

        return CoughScreeningResult(
            date: date,
            durationCategory: durationCategory,
            timingPattern: timingPattern,
            triggers: orderedTriggers,
            redFlags: orderedRedFlags,
            symptomScore: score,
            urgencyLevel: urgency
        )
    }
}
