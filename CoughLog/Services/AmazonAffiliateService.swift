import Foundation

/// 寝室環境・のど保湿セルフケア関連グッズの定義（医療機器・医薬品の効能を標榜しない一般生活用品）
enum CoughCareGood: String, CaseIterable, Identifiable, Sendable {
    case humidifier
    case airPurifier
    case manukaHoney
    case throatLozenges
    case moistMask

    var id: String { rawValue }

    /// SF Symbols アイコン名
    var symbolName: String {
        switch self {
        case .humidifier: return "humidity.fill"
        case .airPurifier: return "air.purifier.fill"
        case .manukaHoney: return "drop.fill"
        case .throatLozenges: return "sparkles"
        case .moistMask: return "facemask.fill"
        }
    }

    /// ローカライズされたグッズ名
    var localizedTitle: String {
        switch self {
        case .humidifier: return String(localized: "goods.humidifier.title")
        case .airPurifier: return String(localized: "goods.air_purifier.title")
        case .manukaHoney: return String(localized: "goods.manuka_honey.title")
        case .throatLozenges: return String(localized: "goods.throat_lozenges.title")
        case .moistMask: return String(localized: "goods.moist_mask.title")
        }
    }

    /// ローカライズされた説明文
    var localizedDescription: String {
        switch self {
        case .humidifier: return String(localized: "goods.humidifier.desc")
        case .airPurifier: return String(localized: "goods.air_purifier.desc")
        case .manukaHoney: return String(localized: "goods.manuka_honey.desc")
        case .throatLozenges: return String(localized: "goods.throat_lozenges.desc")
        case .moistMask: return String(localized: "goods.moist_mask.desc")
        }
    }

    /// ロケールに応じた Amazon 検索キーワード
    func searchKeyword(isJapanLocale: Bool) -> String {
        if isJapanLocale {
            switch self {
            case .humidifier: return "加湿器 寝室 静音 スチーム ハイブリッド"
            case .airPurifier: return "空気清浄機 花粉 ハウスダスト 静音"
            case .manukaHoney: return "マヌカハニー MGO"
            case .throatLozenges: return "のど飴 プロポリス はちみつ"
            case .moistMask: return "就寝用 保湿マスク ぬれマスク"
            }
        } else {
            switch self {
            case .humidifier: return "quiet bedroom humidifier"
            case .airPurifier: return "HEPA bedroom air purifier allergens"
            case .manukaHoney: return "manuka honey MGO"
            case .throatLozenges: return "honey throat lozenges"
            case .moistMask: return "sleep moisturizing mask"
            }
        }
    }
}

/// Amazon アソシエイト用の安全な商品検索 URL を生成するサービス
enum AmazonAffiliateService {
    /// 共通 Amazon アソシエイト ID（日本・Amazon.co.jp）
    static let japanAssociateTag = "shirokumacamp-22"
    /// 米国 Amazon.com アソシエイト ID（未取得時は nil として海外ロケールの物販欄を非表示）
    static let usAssociateTag: String? = nil

    /// 現在のロケールでグッズ欄（Amazon アソシエイトリンク）を表示可能か判定する
    static func isAvailable(locale: Locale = .current) -> Bool {
        if isJapanLocale(locale) {
            return true
        }
        return usAssociateTag != nil
    }

    /// 現在のロケールが日本（日本語または日本リージョン）かどうかを判定する
    static func isJapanLocale(_ locale: Locale = .current) -> Bool {
        if locale.region?.identifier.uppercased() == "JP" {
            return true
        }
        if locale.language.languageCode?.identifier.lowercased() == "ja" {
            return true
        }
        return false
    }

    /// 指定されたグッズの Amazon 検索 URL を URLComponents で安全に生成する
    static func searchURL(for good: CoughCareGood, locale: Locale = .current) -> URL? {
        let isJP = isJapanLocale(locale)
        let keyword = good.searchKeyword(isJapanLocale: isJP)
        return searchURL(keyword: keyword, isJapanLocale: isJP)
    }

    /// 任意の検索キーワードから Amazon 検索 URL を生成する
    static func searchURL(keyword: String, isJapanLocale: Bool) -> URL? {
        var components = URLComponents()
        components.scheme = "https"
        if isJapanLocale {
            components.host = "www.amazon.co.jp"
            components.path = "/s"
            components.queryItems = [
                URLQueryItem(name: "k", value: keyword),
                URLQueryItem(name: "tag", value: japanAssociateTag)
            ]
        } else {
            guard let usTag = usAssociateTag else { return nil }
            components.host = "www.amazon.com"
            components.path = "/s"
            components.queryItems = [
                URLQueryItem(name: "k", value: keyword),
                URLQueryItem(name: "tag", value: usTag)
            ]
        }
        return components.url
    }
}
