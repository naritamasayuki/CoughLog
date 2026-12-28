import XCTest
@testable import CoughLog

final class LocalizationTests: XCTestCase {
    func testAllEnumsReturnNonEmptyLocalizedTitles() {
        for level in CoughIntensityLevel.allCases {
            XCTAssertFalse(level.localizedTitle.isEmpty)
            XCTAssertFalse(level.localizedGuidance.isEmpty)
        }
        for sensitivity in AudioSensitivity.allCases {
            XCTAssertFalse(sensitivity.localizedTitle.isEmpty)
        }
        for tag in CoughCareTag.allCases {
            XCTAssertFalse(tag.localizedTitle.isEmpty)
        }
        for duration in CoughDurationCategory.allCases {
            XCTAssertFalse(duration.localizedTitle.isEmpty)
        }
        for timing in CoughTimingPattern.allCases {
            XCTAssertFalse(timing.localizedTitle.isEmpty)
        }
        for trigger in CoughTriggerType.allCases {
            XCTAssertFalse(trigger.localizedTitle.isEmpty)
        }
        for redFlag in CoughRedFlagType.allCases {
            XCTAssertFalse(redFlag.localizedTitle.isEmpty)
        }
        for urgency in ConsultationUrgencyLevel.allCases {
            XCTAssertFalse(urgency.localizedTitle.isEmpty)
            XCTAssertFalse(urgency.localizedRecommendation.isEmpty)
        }
        for good in CoughCareGood.allCases {
            XCTAssertFalse(good.localizedTitle.isEmpty)
            XCTAssertFalse(good.localizedDescription.isEmpty)
        }
    }
}
