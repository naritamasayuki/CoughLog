import XCTest
@testable import CoughLog

final class MonetizationAndExportTests: XCTestCase {
    func testAmazonAffiliateUsesShirokumacamp22InJapanAndHidesInUS() {
        let jpLocale = Locale(identifier: "ja_JP")
        XCTAssertTrue(AmazonAffiliateService.isAvailable(locale: jpLocale))

        for good in CoughCareGood.allCases {
            let url = AmazonAffiliateService.searchURL(for: good, locale: jpLocale)
            XCTAssertNotNil(url)
            XCTAssertEqual(url?.host, "www.amazon.co.jp")
            XCTAssertTrue(url?.absoluteString.contains("tag=shirokumacamp-22") ?? false)
        }

        let usLocale = Locale(identifier: "en_US")
        XCTAssertFalse(AmazonAffiliateService.isAvailable(locale: usLocale))
        XCTAssertNil(AmazonAffiliateService.searchURL(for: .humidifier, locale: usLocale))
    }

    func testRemedyAnalyticsComparesTagsAndExcludesSimulatedSessions() {
        let nightWithHumidifier = CoughAudioSession(
            durationSeconds: 25_200,
            events: [CoughAudioEvent(startOffsetSeconds: 100, durationSeconds: 1, peakDecibels: -35, confidence: 0.7)],
            normalizedLevels: [0.2],
            totalCoughCount: 2,
            coughBoutCount: 0,
            isSimulated: false,
            tags: [.humidifier]
        )
        let nightWithoutHumidifier = CoughAudioSession(
            durationSeconds: 25_200,
            events: [CoughAudioEvent(startOffsetSeconds: 100, durationSeconds: 1, peakDecibels: -20, confidence: 0.9)],
            normalizedLevels: [0.8],
            totalCoughCount: 28,
            coughBoutCount: 3,
            isSimulated: false,
            tags: []
        )
        let simulatedDemo = CoughAudioAnalyzer.makeSimulatedSession(tags: [.humidifier])

        let summaries = RemedyAnalyticsService.analyze(
            sessions: [nightWithHumidifier, nightWithoutHumidifier, simulatedDemo]
        )
        XCTAssertEqual(summaries.count, 1)
        XCTAssertEqual(summaries.first?.tag, .humidifier)
        XCTAssertEqual(summaries.first?.sessionCount, 1) // デモは除外される
        XCTAssertLessThan(summaries.first?.scoreDelta ?? 0, 0)
    }

    func testDoctorReportPDFGeneratesValidHeader() throws {
        let session = CoughAudioSession(
            durationSeconds: 21_600,
            events: [CoughAudioEvent(startOffsetSeconds: 3600, durationSeconds: 1.2, peakDecibels: -25, confidence: 0.85, isPartOfBout: true)],
            normalizedLevels: [0.3, 0.6],
            totalCoughCount: 9,
            coughBoutCount: 1,
            peakHour: 3,
            isSimulated: false,
            tags: [.humidifier],
            note: "深夜3時に乾いた咳"
        )
        let screening = CoughScreeningCalculator.evaluate(
            durationCategory: .threeToEightWeeks,
            timingPattern: .lateNightToDawn,
            triggers: [.dryCough],
            redFlags: []
        )

        let pdfURL = ReportExportService.generateDoctorReportPDF(
            screenings: [screening],
            audioSessions: [session],
            includeExtendedSessions: true
        )
        let unwrappedURL = try XCTUnwrap(pdfURL)
        let pdfData = try Data(contentsOf: unwrappedURL)
        XCTAssertGreaterThan(pdfData.count, 1000)
        let header = String(data: pdfData.prefix(5), encoding: .ascii)
        XCTAssertEqual(header, "%PDF-")
    }

    @MainActor
    func testMorningInterstitialOncePerDayGate() {
        let suiteName = "CoughLogAdGateTest_\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let now = Date()
        XCTAssertFalse(AdService.canPresentMorningInterstitialToday(isFeatureUnlocked: true, isRecording: false, defaults: defaults, now: now))
        XCTAssertFalse(AdService.canPresentMorningInterstitialToday(isFeatureUnlocked: false, isRecording: true, defaults: defaults, now: now))
        XCTAssertTrue(AdService.canPresentMorningInterstitialToday(isFeatureUnlocked: false, isRecording: false, defaults: defaults, now: now))

        AdService.recordMorningInterstitialPresented(defaults: defaults, now: now)
        XCTAssertFalse(AdService.canPresentMorningInterstitialToday(isFeatureUnlocked: false, isRecording: false, defaults: defaults, now: now))
    }

    @MainActor
    func testPlusRewardedTrialDailyLimitAndThirdNightPrompt() {
        let suiteName = "CoughLogPlusTest_\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let service = PlusEntitlementService(userDefaults: defaults)
        XCTAssertFalse(service.isFeatureUnlocked)

        XCTAssertTrue(service.grantRewardedTrial())
        XCTAssertTrue(service.isFeatureUnlocked)
        XCTAssertTrue(service.grantRewardedTrial())
        // 1日2回上限のため3回目は拒否
        XCTAssertFalse(service.grantRewardedTrial())

        XCTAssertFalse(service.shouldShowPostThirdNightPrompt(realSessionCount: 2))
        XCTAssertTrue(service.shouldShowPostThirdNightPrompt(realSessionCount: 3))
        // 一度表示したら二度目は出さない
        XCTAssertFalse(service.shouldShowPostThirdNightPrompt(realSessionCount: 4))
    }

    func testAnonymousFeedbackStripsVersionWhenOptedOut() throws {
        let service = AnonymousFeedbackService()
        let request = try service.buildRequest(
            category: .featureRequest,
            customSubject: "PDF改善要望",
            message: "グラフが見やすいです",
            includeDeviceInfo: false,
            appVersion: "1.0.0",
            buildNumber: "1",
            osVersion: "18.0",
            localeIdentifier: "ja_JP"
        )

        let bodyData = try XCTUnwrap(request.httpBody)
        let payload = try JSONDecoder().decode(AnonymousFeedbackPayload.self, from: bodyData)
        XCTAssertEqual(payload.appVersion, "-")
        XCTAssertEqual(payload._honey, "")
        XCTAssertFalse(payload.message.contains("ja_JP"))
        XCTAssertTrue(payload._subject.hasPrefix("【せきレコ】"))
    }
}
