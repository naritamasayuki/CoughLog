import Foundation
import os
import UIKit

/// ユーザーフィードバックの種別
enum FeedbackCategory: String, CaseIterable, Identifiable, Sendable {
    case featureRequest
    case bugReport
    case general

    var id: String { rawValue }

    var localizedTitle: String {
        switch self {
        case .featureRequest:
            return String(localized: "feedback.category.feature")
        case .bugReport:
            return String(localized: "feedback.category.bug")
        case .general:
            return String(localized: "feedback.category.general")
        }
    }

    var githubLabel: String {
        switch self {
        case .featureRequest: return "enhancement"
        case .bugReport: return "bug"
        case .general: return "feedback"
        }
    }

    var subjectPrefix: String {
        switch self {
        case .featureRequest: return "[Feature]"
        case .bugReport: return "[Bug]"
        case .general: return "[Feedback]"
        }
    }
}

/// フィードバック送信用の本文・URLを組み立てる純粋ロジック
enum FeedbackBuilder {
    static let githubIssuesBaseURL = "https://github.com/naritamasayuki/CoughLog/issues/new"
    static let supportEmail = "doronko.narunaru@gmail.com"

    static func makeSubject(category: FeedbackCategory, customSubject: String) -> String {
        let trimmed = customSubject.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            return "\(category.subjectPrefix) CoughLog \(category.localizedTitle)"
        }
        return "\(category.subjectPrefix) \(trimmed)"
    }

    static func makeBody(
        category: FeedbackCategory,
        message: String,
        includeDeviceInfo: Bool,
        appVersion: String,
        buildNumber: String,
        osVersion: String,
        localeIdentifier: String
    ) -> String {
        var lines: [String] = []
        lines.append("Category: \(category.localizedTitle)")
        lines.append("")
        lines.append(message.trimmingCharacters(in: .whitespacesAndNewlines))

        if includeDeviceInfo {
            lines.append("")
            lines.append("---")
            lines.append("App Version: \(appVersion) (\(buildNumber))")
            lines.append("OS: iOS \(osVersion)")
            lines.append("Locale: \(localeIdentifier)")
        }

        return lines.joined(separator: "\n")
    }

    static func makeGitHubIssueURL(
        category: FeedbackCategory,
        subject: String,
        body: String
    ) -> URL? {
        var components = URLComponents(string: githubIssuesBaseURL)
        components?.queryItems = [
            URLQueryItem(name: "title", value: subject),
            URLQueryItem(name: "body", value: body),
            URLQueryItem(name: "labels", value: category.githubLabel)
        ]
        return components?.url
    }

    static func makeMailtoURL(subject: String, body: String) -> URL? {
        var components = URLComponents()
        components.scheme = "mailto"
        components.path = supportEmail
        components.queryItems = [
            URLQueryItem(name: "subject", value: subject),
            URLQueryItem(name: "body", value: body)
        ]
        return components.url
    }

    @MainActor
    static func makeCurrentBody(
        category: FeedbackCategory,
        message: String,
        includeDeviceInfo: Bool
    ) -> String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "unknown"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "unknown"
        let osVersion = UIDevice.current.systemVersion
        let localeID = Locale.current.identifier

        return makeBody(
            category: category,
            message: message,
            includeDeviceInfo: includeDeviceInfo,
            appVersion: version,
            buildNumber: build,
            osVersion: osVersion,
            localeIdentifier: localeID
        )
    }
}

/// 匿名フィードバック送信時のエラー定義
enum AnonymousFeedbackError: LocalizedError {
    case emptyMessage
    case serverError(statusCode: Int)
    case networkError(Error)

    var errorDescription: String? {
        switch self {
        case .emptyMessage:
            return String(localized: "feedback.error.empty")
        case .serverError:
            return String(localized: "feedback.error.server")
        case .networkError:
            return String(localized: "feedback.error.network")
        }
    }
}

/// FormSubmit 宛ての匿名送信ペイロード（氏名・メールアドレス・録音や健康データは一切含めない）
struct AnonymousFeedbackPayload: Codable, Equatable {
    let category: String
    let message: String
    let appVersion: String
    let _subject: String
    let _captcha: String
    let _template: String
    let _honey: String
}

/// FormSubmit（https://formsubmit.co）を利用して完全匿名で要望・不具合報告を送信するサービス
final class AnonymousFeedbackService {
    // 公開ソースにメールアドレスを露出させないため FormSubmit 発行のランダムエイリアスを使用
    static let endpointURL = URL(string: "https://formsubmit.co/ajax/1c4b408efd91d99ee06dc7dce2764b4a")!
    private static let logger = Logger(subsystem: "com.naritamasayuki.coughlog", category: "AnonymousFeedback")

    private let session: URLSession

    init(session: URLSession = .shared) {
        self.session = session
    }

    func buildRequest(
        category: FeedbackCategory,
        customSubject: String,
        message: String,
        includeDeviceInfo: Bool,
        appVersion: String,
        buildNumber: String,
        osVersion: String,
        localeIdentifier: String
    ) throws -> URLRequest {
        let trimmed = message.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw AnonymousFeedbackError.emptyMessage
        }

        let bodyText = FeedbackBuilder.makeBody(
            category: category,
            message: trimmed,
            includeDeviceInfo: includeDeviceInfo,
            appVersion: appVersion,
            buildNumber: buildNumber,
            osVersion: osVersion,
            localeIdentifier: localeIdentifier
        )
        let subjectText = FeedbackBuilder.makeSubject(category: category, customSubject: customSubject)

        let payload = AnonymousFeedbackPayload(
            category: category.localizedTitle,
            message: bodyText,
            appVersion: includeDeviceInfo ? "\(appVersion) (\(buildNumber))" : "-",
            _subject: "【せきレコ】\(subjectText)",
            _captcha: "false",
            _template: "table",
            _honey: ""
        )

        var request = URLRequest(url: Self.endpointURL)
        request.httpMethod = "POST"
        request.timeoutInterval = 30
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.httpBody = try JSONEncoder().encode(payload)
        return request
    }

    static func validateResponse(data: Data, response: URLResponse) throws {
        guard let http = response as? HTTPURLResponse else {
            throw AnonymousFeedbackError.serverError(statusCode: -1)
        }
        guard (200...299).contains(http.statusCode) else {
            let body = String(data: data, encoding: .utf8) ?? ""
            logger.error("匿名フィードバックサーバーエラー status=\(http.statusCode) body=\(body)")
            throw AnonymousFeedbackError.serverError(statusCode: http.statusCode)
        }
        if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let rawSuccess = json["success"] {
            let isSuccessString = (rawSuccess as? String)?.lowercased() == "true"
            let isSuccessBool = (rawSuccess as? Bool) == true
            if !isSuccessString && !isSuccessBool {
                let reason = json["message"] as? String ?? "unknown"
                logger.error("匿名フィードバック送信拒否: \(reason)")
                throw AnonymousFeedbackError.serverError(statusCode: http.statusCode)
            }
        }
    }

    @MainActor
    func submit(
        category: FeedbackCategory,
        customSubject: String,
        message: String,
        includeDeviceInfo: Bool
    ) async throws {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "unknown"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "unknown"
        let osVersion = UIDevice.current.systemVersion
        let localeID = Locale.current.identifier

        let request = try buildRequest(
            category: category,
            customSubject: customSubject,
            message: message,
            includeDeviceInfo: includeDeviceInfo,
            appVersion: version,
            buildNumber: build,
            osVersion: osVersion,
            localeIdentifier: localeID
        )

        do {
            let (data, response) = try await session.data(for: request)
            try Self.validateResponse(data: data, response: response)
        } catch let error as AnonymousFeedbackError {
            throw error
        } catch {
            Self.logger.error("匿名フィードバック通信エラー: \(error.localizedDescription)")
            throw AnonymousFeedbackError.networkError(error)
        }
    }
}
