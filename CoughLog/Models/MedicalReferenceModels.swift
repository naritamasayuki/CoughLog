import Foundation

/// 医療情報サポートとして案内する公的機関・専門学会の参考資料モデル（Apple Guideline 1.4.1 対応）
struct MedicalReferenceSource: Identifiable, Equatable, Sendable {
    let id: String
    let organizationKey: String
    let titleKey: String
    let summaryKey: String
    let urlString: String

    var url: URL? {
        URL(string: urlString)
    }

    var localizedOrganization: String {
        String(localized: String.LocalizationValue(organizationKey))
    }

    var localizedTitle: String {
        String(localized: String.LocalizationValue(titleKey))
    }

    var localizedSummary: String {
        String(localized: String.LocalizationValue(summaryKey))
    }
}

/// 医療情報サポート・出典一覧プロバイダ
enum MedicalReferenceCatalog {
    /// 公的機関および呼吸器・アレルギー関連専門学会の公式情報源一覧
    static let officialSources: [MedicalReferenceSource] = [
        MedicalReferenceSource(
            id: "jrs",
            organizationKey: "medical.ref.jrs.org",
            titleKey: "medical.ref.jrs.title",
            summaryKey: "medical.ref.jrs.summary",
            urlString: "https://www.jrs.or.jp/citizen/disease/b/"
        ),
        MedicalReferenceSource(
            id: "erca",
            organizationKey: "medical.ref.erca.org",
            titleKey: "medical.ref.erca.title",
            summaryKey: "medical.ref.erca.summary",
            urlString: "https://www.erca.go.jp/yobou/zensoku/basic/adult/"
        ),
        MedicalReferenceSource(
            id: "allergy_portal",
            organizationKey: "medical.ref.allergy.org",
            titleKey: "medical.ref.allergy.title",
            summaryKey: "medical.ref.allergy.summary",
            urlString: "https://allergyportal.jp/knowledge/asthma/"
        ),
        MedicalReferenceSource(
            id: "nih_medlineplus",
            organizationKey: "medical.ref.nih.org",
            titleKey: "medical.ref.nih.title",
            summaryKey: "medical.ref.nih.summary",
            urlString: "https://medlineplus.gov/cough.html"
        ),
        MedicalReferenceSource(
            id: "gina",
            organizationKey: "medical.ref.gina.org",
            titleKey: "medical.ref.gina.title",
            summaryKey: "medical.ref.gina.summary",
            urlString: "https://ginasthma.org/"
        )
    ]
}
