import Foundation

/// 室内環境・セルフケアタグごとの夜間せき比較サマリー
struct TagEffectivenessSummary: Identifiable, Equatable, Sendable {
    var id: String { tag.id }
    let tag: CoughCareTag
    let sessionCount: Int
    /// タグありセッションの平均せき負荷スコア
    let averageScoreWithTag: Double
    /// タグなしセッションの平均せき負荷スコア（比較対象がない場合は nil）
    let averageScoreWithoutTag: Double?

    /// 変化量（マイナスならせき負荷スコア低下＝落ち着く傾向、プラスなら増加傾向）
    var scoreDelta: Double? {
        guard let baseline = averageScoreWithoutTag else { return nil }
        return averageScoreWithTag - baseline
    }
}

/// 過去の夜間せき録音履歴から「どの室内対策時に咳が少ないか／どの誘因で増えるか」を集計するサービス
enum RemedyAnalyticsService {
    /// タグ別の平均せき負荷スコアおよびタグなし時との差分を算出する（デモ結果は除外）
    static func analyze(sessions: [CoughAudioSession]) -> [TagEffectivenessSummary] {
        let realSessions = sessions.filter { !$0.isSimulated }
        guard !realSessions.isEmpty else { return [] }

        var results: [TagEffectivenessSummary] = []
        for tag in CoughCareTag.allCases {
            let withTag = realSessions.filter { $0.tags.contains(tag) }
            guard !withTag.isEmpty else { continue }

            let withoutTag = realSessions.filter { !$0.tags.contains(tag) }
            let avgWith = Double(withTag.map(\.coughScore).reduce(0, +)) / Double(withTag.count)
            let avgWithout: Double? = withoutTag.isEmpty
                ? nil
                : Double(withoutTag.map(\.coughScore).reduce(0, +)) / Double(withoutTag.count)

            results.append(
                TagEffectivenessSummary(
                    tag: tag,
                    sessionCount: withTag.count,
                    averageScoreWithTag: avgWith,
                    averageScoreWithoutTag: avgWithout
                )
            )
        }

        // 改善幅が大きい順（deltaが小さい順）、比較対象がないものは末尾
        return results.sorted { lhs, rhs in
            switch (lhs.scoreDelta, rhs.scoreDelta) {
            case let (l?, r?): return l < r
            case (_?, nil): return true
            case (nil, _?): return false
            case (nil, nil): return lhs.sessionCount > rhs.sessionCount
            }
        }
    }
}
