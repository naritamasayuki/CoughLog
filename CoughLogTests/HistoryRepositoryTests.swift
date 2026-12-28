import XCTest
@testable import CoughLog

final class HistoryRepositoryTests: XCTestCase {
    private var tempDir: URL!
    private var repository: HistoryRepository!

    override func setUpWithError() throws {
        tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("CoughLogRepoTests_\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        repository = HistoryRepository(baseDirectoryURL: tempDir)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: tempDir)
    }

    func testSaveAndLoadRoundTrip() throws {
        let session = CoughAudioSession(
            durationSeconds: 7200,
            audioFileName: "cough_100.m4a",
            analysisStartOffsetInFile: 600,
            events: [
                CoughAudioEvent(startOffsetSeconds: 120, durationSeconds: 1.1, peakDecibels: -22, confidence: 0.84, isPartOfBout: false)
            ],
            normalizedLevels: [0.2, 0.7, 0.3],
            totalCoughCount: 1,
            coughBoutCount: 0,
            peakHour: 2,
            tags: [.humidifier, .mask],
            morningRating: 4,
            note: "明け方少し楽だった"
        )
        let screening = CoughScreeningCalculator.evaluate(
            durationCategory: .threeToEightWeeks,
            timingPattern: .lateNightToDawn,
            triggers: [.dryCough, .coldAirOrTempChange],
            redFlags: []
        )

        try repository.save(HistoryStoreData(screenings: [screening], audioSessions: [session]))
        let loaded = try repository.load()

        XCTAssertEqual(loaded.audioSessions.count, 1)
        XCTAssertEqual(loaded.audioSessions.first?.tags, [.humidifier, .mask])
        XCTAssertEqual(loaded.audioSessions.first?.analysisStartOffsetInFile, 600)
        XCTAssertEqual(loaded.screenings.count, 1)
    }

    func testCorruptedJSONIsBackedUpInsteadOfLost() throws {
        let jsonURL = tempDir.appendingPathComponent("history.json")
        try Data("{ invalid json !!!".utf8).write(to: jsonURL)

        XCTAssertThrowsError(try repository.load())
        XCTAssertFalse(FileManager.default.fileExists(atPath: jsonURL.path))

        let files = try FileManager.default.contentsOfDirectory(atPath: tempDir.path)
        XCTAssertTrue(files.contains { $0.hasPrefix("history.corrupt-") })
    }

    func testOrphanedAudioFilesDetection() throws {
        let recDir = try repository.ensureAudioDirectoryURL()
        let linkedURL = recDir.appendingPathComponent("cough_linked.m4a")
        let orphanURL = recDir.appendingPathComponent("cough_orphan.m4a")
        try Data("a".utf8).write(to: linkedURL)
        try Data("b".utf8).write(to: orphanURL)

        let orphans = repository.orphanedAudioFileURLs(referencedFileNames: ["cough_linked.m4a"])
        XCTAssertEqual(orphans.map(\.lastPathComponent), ["cough_orphan.m4a"])
    }
}
