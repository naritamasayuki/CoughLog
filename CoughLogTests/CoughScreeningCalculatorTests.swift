import XCTest
@testable import CoughLog

final class CoughScreeningCalculatorTests: XCTestCase {
    func testShortMildCoughRecommendsObservation() {
        let result = CoughScreeningCalculator.evaluate(
            durationCategory: .underThreeWeeks,
            timingPattern: .daytimeOrNoPattern,
            triggers: [.dryCough],
            redFlags: []
        )

        XCTAssertEqual(result.urgencyLevel, .selfCareObservation)
        XCTAssertEqual(result.symptomScore, 1)
    }

    func testProlongedThreeToEightWeeksRecommendsConsultation() {
        let result = CoughScreeningCalculator.evaluate(
            durationCategory: .threeToEightWeeks,
            timingPattern: .lateNightToDawn,
            triggers: [.dryCough, .lingeringAfterCold],
            redFlags: []
        )

        XCTAssertEqual(result.urgencyLevel, .considerConsultation)
        XCTAssertEqual(result.symptomScore, 6)
    }

    func testRedFlagOrChronicOverEightWeeksRecommendsPromptVisit() {
        let redFlagResult = CoughScreeningCalculator.evaluate(
            durationCategory: .underThreeWeeks,
            timingPattern: .bedtimeOrWakeup,
            triggers: [],
            redFlags: [.wheezingSound]
        )
        XCTAssertEqual(redFlagResult.urgencyLevel, .promptMedicalVisit)

        let chronicResult = CoughScreeningCalculator.evaluate(
            durationCategory: .overEightWeeks,
            timingPattern: .daytimeOrNoPattern,
            triggers: [],
            redFlags: []
        )
        XCTAssertEqual(chronicResult.urgencyLevel, .promptMedicalVisit)
    }

    func testMedicalReferenceCatalogHasValidAuthoritativeHTTPSLinks() {
        XCTAssertGreaterThanOrEqual(MedicalReferenceCatalog.officialSources.count, 5)
        for source in MedicalReferenceCatalog.officialSources {
            XCTAssertNotNil(source.url, "Invalid URL for \(source.id)")
            XCTAssertEqual(source.url?.scheme, "https")
            XCTAssertFalse(source.localizedOrganization.isEmpty)
            XCTAssertFalse(source.localizedTitle.isEmpty)
            XCTAssertFalse(source.localizedSummary.isEmpty)
        }
    }
}
