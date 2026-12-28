import Foundation
import os
import SwiftUI

/// アプリ全体の状態管理と履歴永続化を担うストア
@MainActor
final class AppState: ObservableObject {
    @Published var screenings: [CoughScreeningResult] = []
    @Published var audioSessions: [CoughAudioSession] = []
    @Published var sensitivity: AudioSensitivity {
        didSet {
            UserDefaults.standard.set(sensitivity.rawValue, forKey: Self.sensitivityKey)
        }
    }
    @Published var alertErrorMessage: String?

    let repository: HistoryRepository
    private static let sensitivityKey = "cough_analysis_sensitivity"
    private let logger = Logger(subsystem: "com.naritamasayuki.coughlog", category: "AppState")

    init(repository: HistoryRepository = HistoryRepository()) {
        self.repository = repository
        let savedSensitivity = UserDefaults.standard.string(forKey: Self.sensitivityKey)
        self.sensitivity = savedSensitivity.flatMap(AudioSensitivity.init(rawValue:)) ?? .standard
        loadHistory()
    }

    func loadHistory() {
        do {
            let store = try repository.load()
            screenings = store.screenings.sorted { $0.date > $1.date }
            audioSessions = store.audioSessions.sorted { $0.recordedAt > $1.recordedAt }
        } catch {
            logger.error("履歴読み込みエラー: \(error.localizedDescription)")
            alertErrorMessage = error.localizedDescription
        }
    }

    func addScreeningResult(_ result: CoughScreeningResult) {
        screenings.insert(result, at: 0)
        persistHistory()
    }

    func addAudioSession(_ session: CoughAudioSession) {
        audioSessions.append(session)
        audioSessions.sort { $0.recordedAt > $1.recordedAt }
        persistHistory()
    }

    func updateAudioSessionTags(sessionID: UUID, tags: [CoughCareTag]) {
        guard let idx = audioSessions.firstIndex(where: { $0.id == sessionID }) else { return }
        audioSessions[idx].tags = tags
        persistHistory()
    }

    func updateAudioSessionJournal(sessionID: UUID, morningRating: Int?, note: String) {
        guard let idx = audioSessions.firstIndex(where: { $0.id == sessionID }) else { return }
        audioSessions[idx].morningRating = morningRating
        audioSessions[idx].note = note
        persistHistory()
    }

    func deleteScreening(at offsets: IndexSet) {
        screenings.remove(atOffsets: offsets)
        persistHistory()
    }

    func deleteAudioSession(at offsets: IndexSet) {
        for index in offsets {
            let session = audioSessions[index]
            repository.deleteAudioFile(named: session.audioFileName)
        }
        audioSessions.remove(atOffsets: offsets)
        persistHistory()
    }

    func clearAllHistory() {
        do {
            try repository.clearAll()
            screenings = []
            audioSessions = []
        } catch {
            logger.error("履歴削除エラー: \(error.localizedDescription)")
            alertErrorMessage = error.localizedDescription
        }
    }

    private func persistHistory() {
        do {
            let store = HistoryStoreData(screenings: screenings, audioSessions: audioSessions)
            try repository.save(store)
        } catch {
            logger.error("履歴保存エラー: \(error.localizedDescription)")
            alertErrorMessage = error.localizedDescription
        }
    }
}

@main
struct CoughLogApp: App {
    @StateObject private var appState = AppState()
    @StateObject private var notificationService = NotificationService()
    @StateObject private var adService = AdService()
    @StateObject private var plusService = PlusEntitlementService()
    @StateObject private var rewardedService = RewardedTrialService()
    @StateObject private var recorderService = AudioRecorderService()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(appState)
                .environmentObject(notificationService)
                .environmentObject(adService)
                .environmentObject(plusService)
                .environmentObject(rewardedService)
                .environmentObject(recorderService)
                .task {
                    guard ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil else {
                        return
                    }
                    if UserDefaults.standard.bool(forKey: "has_seen_onboarding") {
                        await adService.configureIfNeeded()
                    }
                }
        }
    }
}
