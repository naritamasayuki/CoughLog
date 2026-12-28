import SwiftUI
import UIKit
import UserNotifications

/// 夜間せき録音・オンデバイス自動カウント画面（初期表示メインタブ）
struct CoughMonitorView: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var recorderService: AudioRecorderService
    @EnvironmentObject private var notificationService: NotificationService

    @AppStorage("auto_stop_enabled") private var autoStopEnabled = false
    @AppStorage("auto_stop_hour") private var autoStopHour = 7
    @AppStorage("auto_stop_minute") private var autoStopMinute = 0

    @State private var isAnalyzing = false
    @State private var selectedSession: CoughAudioSession?
    @State private var selectedTags: [CoughCareTag] = []
    @State private var delayMinutes: Int = 0
    @State private var wakeUpTime: Date = Calendar.current.date(bySettingHour: 7, minute: 0, second: 0, of: Date()) ?? Date()
    @State private var recorderErrorMessage: String?
    @State private var showPermissionSettingsAlert = false
    @State private var showStopConfirm = false
    @State private var showLowBatteryWarning = false
    @State private var acknowledgedLowBattery = false
    @State private var orphanedAudioURLs: [URL] = []

    private let delayOptions = [0, 10, 20, 30]

    private var isCountingDownDelay: Bool {
        recorderService.remainingDelaySeconds > 0
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    // 常時表示の免責事項＋医療情報サポート導線
                    DisclaimerBanner()

                    // 未解析録音ファイルの回収カード
                    if let firstOrphan = orphanedAudioURLs.first, !recorderService.isRecording, !isAnalyzing {
                        VStack(alignment: .leading, spacing: 10) {
                            Label(String(localized: "monitor.orphan.title"), systemImage: "waveform.badge.exclamationmark")
                                .font(.subheadline.bold())
                                .foregroundStyle(.orange)
                            Text(String(localized: "monitor.orphan.description"))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            HStack(spacing: 10) {
                                Button(role: .destructive) {
                                    discardOrphanedAudio(at: firstOrphan)
                                } label: {
                                    Text(String(localized: "monitor.orphan.discard"))
                                        .frame(maxWidth: .infinity)
                                }
                                .buttonStyle(.bordered)

                                Button {
                                    Task {
                                        await recoverOrphanedAudio(at: firstOrphan)
                                    }
                                } label: {
                                    Text(String(localized: "monitor.orphan.analyze"))
                                        .frame(maxWidth: .infinity)
                                }
                                .buttonStyle(.borderedProminent)
                            }
                        }
                        .padding()
                        .background(Color.orange.opacity(0.08))
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                    }

                    // 録音コントロールカード
                    VStack(spacing: 16) {
                        ZStack {
                            Circle()
                                .fill(recorderService.isRecording ? Color.red.opacity(0.15) : Color.teal.opacity(0.12))
                                .frame(width: 136, height: 136)
                                .scaleEffect(recorderService.isRecording ? 1.0 + recorderService.currentMeterLevel * 0.22 : 1.0)
                                .animation(.easeOut(duration: 0.15), value: recorderService.currentMeterLevel)

                            Image(systemName: recorderService.isRecording ? "waveform" : "mic.fill")
                                .font(.system(size: 46))
                                .foregroundStyle(recorderService.isRecording ? .red : .teal)
                        }

                        if isCountingDownDelay {
                            VStack(spacing: 6) {
                                Text(String(localized: "monitor.delay.counting_down"))
                                    .font(.subheadline.bold())
                                    .foregroundStyle(.orange)
                                Text(formattedDuration(TimeInterval(recorderService.remainingDelaySeconds)))
                                    .font(.largeTitle.weight(.bold))
                                    .foregroundStyle(.orange)
                                    .monospacedDigit()
                            }
                        } else {
                            let effectiveElapsed = max(0, recorderService.elapsedSeconds - recorderService.configuredDelaySeconds)
                            Text(formattedDuration(effectiveElapsed))
                                .font(.largeTitle.weight(.bold))
                                .monospacedDigit()
                        }

                        ProgressView(value: recorderService.currentMeterLevel)
                            .tint(recorderService.isRecording ? .red : .teal)
                            .padding(.horizontal, 32)

                        if !recorderService.isRecording && !isCountingDownDelay && !isAnalyzing {
                            // 入眠待ちディレイ設定
                            VStack(spacing: 6) {
                                Text(String(localized: "monitor.delay.title"))
                                    .font(.caption.bold())
                                    .foregroundStyle(.secondary)
                                Picker("", selection: $delayMinutes) {
                                    ForEach(delayOptions, id: \.self) { mins in
                                        Text(
                                            mins == 0
                                                ? String(localized: "monitor.delay.none")
                                                : String(localized: "monitor.delay.minutes \(mins)")
                                        ).tag(mins)
                                    }
                                }
                                .pickerStyle(.segmented)
                            }
                            .padding(.horizontal, 8)

                            // 起床時刻での自動停止設定
                            VStack(spacing: 8) {
                                Toggle(String(localized: "monitor.autostop.toggle"), isOn: $autoStopEnabled)
                                    .font(.caption.bold())
                                    .onChange(of: autoStopEnabled) { _, newValue in
                                        guard newValue else { return }
                                        Task {
                                            let center = UNUserNotificationCenter.current()
                                            let settings = await center.notificationSettings()
                                            if settings.authorizationStatus == .notDetermined {
                                                _ = try? await center.requestAuthorization(options: [.alert, .sound])
                                            }
                                        }
                                    }
                                if autoStopEnabled {
                                    DatePicker(
                                        String(localized: "monitor.autostop.time"),
                                        selection: $wakeUpTime,
                                        displayedComponents: .hourAndMinute
                                    )
                                    .font(.caption)
                                    .onChange(of: wakeUpTime) { _, newValue in
                                        let comps = Calendar.current.dateComponents([.hour, .minute], from: newValue)
                                        autoStopHour = comps.hour ?? 7
                                        autoStopMinute = comps.minute ?? 0
                                    }
                                    Text(String(localized: "monitor.autostop.notify_hint"))
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                }
                            }
                            .padding(.horizontal, 8)
                        } else if recorderService.isRecording && autoStopEnabled {
                            let formattedTime = Calendar.current
                                .date(bySettingHour: autoStopHour, minute: autoStopMinute, second: 0, of: Date())?
                                .formatted(date: .omitted, time: .shortened)
                                ?? String(format: "%02d:%02d", autoStopHour, autoStopMinute)
                            Label(
                                String(localized: "monitor.autostop.scheduled \(formattedTime)"),
                                systemImage: "alarm"
                            )
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        }

                        Label(String(localized: "monitor.bedside_tip"), systemImage: "battery.100.bolt")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)

                        if isAnalyzing {
                            ProgressView(String(localized: "monitor.analyzing"))
                                .padding(.top, 4)
                        } else if isCountingDownDelay {
                            HStack(spacing: 12) {
                                Button(role: .destructive) {
                                    recorderService.cancelRecordingAndDiscard()
                                } label: {
                                    Text(String(localized: "common.cancel"))
                                        .frame(maxWidth: .infinity)
                                }
                                .buttonStyle(.bordered)

                                Button {
                                    recorderService.skipRemainingDelay()
                                } label: {
                                    Text(String(localized: "monitor.delay.start_now"))
                                        .frame(maxWidth: .infinity)
                                }
                                .buttonStyle(.borderedProminent)
                            }
                        } else {
                            Button {
                                if recorderService.isRecording {
                                    showStopConfirm = true
                                } else {
                                    Task {
                                        await handleStartOrStopTap()
                                    }
                                }
                            } label: {
                                Label(
                                    recorderService.isRecording
                                        ? String(localized: "monitor.button.stop")
                                        : String(localized: "monitor.button.start"),
                                    systemImage: recorderService.isRecording ? "stop.fill" : "record.circle"
                                )
                                .font(.headline)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 6)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(recorderService.isRecording ? .red : .teal)
                            .confirmationDialog(
                                String(localized: "monitor.stop_confirm.title"),
                                isPresented: $showStopConfirm,
                                titleVisibility: .visible
                            ) {
                                Button(String(localized: "monitor.button.stop"), role: .destructive) {
                                    guard recorderService.isRecording else { return }
                                    Task {
                                        await handleStartOrStopTap()
                                    }
                                }
                                Button(String(localized: "common.cancel"), role: .cancel) {}
                            } message: {
                                if recorderService.elapsedSeconds - recorderService.configuredDelaySeconds < 3600 {
                                    Text(String(localized: "monitor.stop_confirm.short_notice"))
                                }
                            }
                        }
                    }
                    .padding(20)
                    .background(Color(.secondarySystemGroupedBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 20))

                    // 就寝時の室内環境・セルフケアタグ選択
                    CoughCareTagPicker(selectedTags: $selectedTags)
                        .padding()
                        .background(Color(.secondarySystemGroupedBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 16))

                    // デモ・レポートプレビュー（履歴やPDFには混ざらない）
                    if !recorderService.isRecording && !isAnalyzing {
                        VStack(alignment: .leading, spacing: 10) {
                            Text(String(localized: "monitor.demo.title"))
                                .font(.headline)
                            Text(String(localized: "monitor.demo.description"))
                                .font(.caption)
                                .foregroundStyle(.secondary)

                            Button {
                                runSimulatedPreview()
                            } label: {
                                Label(String(localized: "monitor.demo.button"), systemImage: "waveform.path.ecg")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.bordered)
                        }
                        .padding()
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color(.secondarySystemGroupedBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                    }
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle(String(localized: "monitor.title"))
            .safeAreaInset(edge: .bottom) {
                if !recorderService.isRecording {
                    AdBannerView()
                }
            }
            .sheet(item: $selectedSession) { session in
                SessionDetailView(session: session, recorderService: recorderService)
            }
            .onAppear {
                if let savedWake = Calendar.current.date(bySettingHour: autoStopHour, minute: autoStopMinute, second: 0, of: Date()) {
                    wakeUpTime = savedWake
                }
                refreshOrphanedAudioURLs()
            }
            .alert(
                String(localized: "common.error"),
                isPresented: Binding(
                    get: { recorderErrorMessage != nil },
                    set: { if !$0 { recorderErrorMessage = nil } }
                )
            ) {
                Button(String(localized: "common.ok"), role: .cancel) {}
            } message: {
                Text(recorderErrorMessage ?? "")
            }
            .alert(String(localized: "monitor.permission.alert_title"), isPresented: $showPermissionSettingsAlert) {
                Button(String(localized: "monitor.permission.open_settings")) {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
                Button(String(localized: "common.cancel"), role: .cancel) {}
            } message: {
                Text(String(localized: "error.mic.permission_denied"))
            }
            .alert(String(localized: "monitor.low_battery.title"), isPresented: $showLowBatteryWarning) {
                Button(String(localized: "monitor.low_battery.start_anyway")) {
                    acknowledgedLowBattery = true
                    Task {
                        await startRecordingNow(delaySeconds: TimeInterval(delayMinutes * 60))
                    }
                }
                Button(String(localized: "common.cancel"), role: .cancel) {}
            } message: {
                Text(String(localized: "monitor.low_battery.message"))
            }
        }
    }

    // MARK: - Actions

    private func handleStartOrStopTap() async {
        if recorderService.isRecording {
            let startedAt = recorderService.recordingStartedAt ?? Date()
            let skipSeconds = recorderService.configuredDelaySeconds
            let interruptions = recorderService.interruptionCount
            let gaps = recorderService.recordingGaps
            guard let recordedURL = recorderService.stopRecording() else { return }

            await analyzeAndSave(
                url: recordedURL,
                startedAt: startedAt,
                ignoreInitialSeconds: skipSeconds,
                interruptionCount: interruptions,
                recordingGaps: gaps,
                triggeredByAutoStop: false
            )
        } else {
            if !acknowledgedLowBattery && isBatteryLowAndUnplugged() {
                showLowBatteryWarning = true
                return
            }
            acknowledgedLowBattery = false
            await startRecordingNow(delaySeconds: TimeInterval(delayMinutes * 60))
        }
    }

    private func startRecordingNow(delaySeconds: TimeInterval) async {
        do {
            let dirURL = try appState.repository.ensureAudioDirectoryURL()
            let maxDuration = NotificationService.calculateAutoStopDuration(
                enabled: autoStopEnabled,
                hour: autoStopHour,
                minute: autoStopMinute
            )
            try await recorderService.startRecording(
                in: dirURL,
                delaySeconds: delaySeconds,
                maxDurationSeconds: maxDuration
            ) { autoStoppedURL in
                let startedAt = recorderService.recordingStartedAt ?? Date()
                let skipSeconds = recorderService.configuredDelaySeconds
                let interruptions = recorderService.interruptionCount
                let gaps = recorderService.recordingGaps
                Task { @MainActor in
                    await analyzeAndSave(
                        url: autoStoppedURL,
                        startedAt: startedAt,
                        ignoreInitialSeconds: skipSeconds,
                        interruptionCount: interruptions,
                        recordingGaps: gaps,
                        triggeredByAutoStop: true
                    )
                }
            }
        } catch AudioRecorderError.permissionDenied {
            showPermissionSettingsAlert = true
        } catch {
            recorderErrorMessage = error.localizedDescription
        }
    }

    private func analyzeAndSave(
        url: URL,
        startedAt: Date,
        ignoreInitialSeconds: TimeInterval,
        interruptionCount: Int,
        recordingGaps: [RecordingGap],
        triggeredByAutoStop: Bool
    ) async {
        isAnalyzing = true
        defer {
            isAnalyzing = false
            refreshOrphanedAudioURLs()
        }

        let sensitivity = appState.sensitivity
        let currentTags = selectedTags

        do {
            var session = try await Task.detached(priority: .userInitiated) {
                try CoughAudioAnalyzer.analyzeFile(
                    at: url,
                    sensitivity: sensitivity,
                    recordedAt: startedAt,
                    ignoreInitialSeconds: ignoreInitialSeconds,
                    interruptionCount: interruptionCount,
                    recordingGaps: recordingGaps
                )
            }.value

            session.tags = currentTags
            appState.addAudioSession(session)
            selectedSession = session

            if triggeredByAutoStop {
                await notificationService.postAnalysisReady()
            }
        } catch {
            recorderErrorMessage = error.localizedDescription
        }
    }

    private func runSimulatedPreview() {
        // デモ結果は履歴・医師向けPDF・対策比較に保存せずプレビューシートのみ表示
        selectedSession = CoughAudioAnalyzer.makeSimulatedSession(tags: selectedTags)
    }

    private func refreshOrphanedAudioURLs() {
        let referenced = Set(appState.audioSessions.compactMap(\.audioFileName))
        var urls = appState.repository.orphanedAudioFileURLs(referencedFileNames: referenced)
        if let activeURL = recorderService.currentRecordingURL, recorderService.isRecording {
            urls.removeAll { $0.lastPathComponent == activeURL.lastPathComponent }
        }
        orphanedAudioURLs = urls
    }

    private func discardOrphanedAudio(at url: URL) {
        appState.repository.deleteAudioFile(named: url.lastPathComponent)
        refreshOrphanedAudioURLs()
    }

    private func recoverOrphanedAudio(at url: URL) async {
        let fileCreationDate: Date = {
            let attrs = try? FileManager.default.attributesOfItem(atPath: url.path)
            return (attrs?[.creationDate] as? Date) ?? Date()
        }()
        await analyzeAndSave(
            url: url,
            startedAt: fileCreationDate,
            ignoreInitialSeconds: 0,
            interruptionCount: 0,
            recordingGaps: [],
            triggeredByAutoStop: false
        )
    }

    private func isBatteryLowAndUnplugged() -> Bool {
        let device = UIDevice.current
        let wasEnabled = device.isBatteryMonitoringEnabled
        device.isBatteryMonitoringEnabled = true
        defer { device.isBatteryMonitoringEnabled = wasEnabled }

        let level = device.batteryLevel
        let state = device.batteryState
        guard level >= 0 else { return false }
        return level < 0.30 && state != .charging && state != .full
    }

    private func formattedDuration(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds))
        let h = total / 3600
        let m = (total % 3600) / 60
        let s = total % 60
        return String(format: "%02d:%02d:%02d", h, m, s)
    }
}
