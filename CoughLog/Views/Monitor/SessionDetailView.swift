import Charts
import StoreKit
import SwiftUI

/// 夜間せき録音セッションの朝レポート・診察時ワンタップ音声再生・PDF共有画面
struct SessionDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.requestReview) private var requestReview
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var adService: AdService
    @EnvironmentObject private var plusService: PlusEntitlementService
    let session: CoughAudioSession
    @ObservedObject var recorderService: AudioRecorderService

    @State private var playbackError: String?
    @State private var editableTags: [CoughCareTag] = []
    @State private var morningRating: Int?
    @State private var noteText: String = ""
    @State private var renderedShareCard: Image?
    @State private var pdfReportURL: URL?
    @State private var shouldAskReviewOnDismiss = false
    @State private var hasCountedReviewTrigger = false
    @State private var showSleepApneaOverlay = false
    @State private var showMedicalSupport = false
    @FocusState private var isNoteFocused: Bool

    private var audioURL: URL? {
        guard let fileName = session.audioFileName else { return nil }
        return appState.repository.audioFileURL(for: fileName)
    }

    private var hourlyBuckets: [HourlyCoughBucket] {
        session.hourlyBuckets()
    }

    private var shareSummaryText: String {
        let dateStr = session.recordedAt.formatted(date: .abbreviated, time: .shortened)
        let peakStr = session.formattedPeakHourRange ?? "—"
        return String(
            localized: "session.share.template \(dateStr) \(session.totalCoughCount) \(session.coughBoutCount) \(peakStr)"
        )
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    if session.isSimulated {
                        Label(String(localized: "session.simulated_badge"), systemImage: "sparkles")
                            .font(.caption.bold())
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(Color.purple.opacity(0.15))
                            .foregroundStyle(.purple)
                            .clipShape(Capsule())
                    }

                    // 1. サマリーカード（せき負荷スコア＋主要4指標）
                    VStack(spacing: 14) {
                        HStack(spacing: 16) {
                            ScoreGaugeView(
                                title: String(localized: "session.metric.cough_score"),
                                score: session.coughScore,
                                maxScore: 100,
                                color: session.intensityLevel.themeColor
                            )

                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Image(systemName: session.intensityLevel.symbolName)
                                        .foregroundStyle(session.intensityLevel.themeColor)
                                    Text(session.intensityLevel.localizedTitle)
                                        .font(.headline)
                                        .foregroundStyle(session.intensityLevel.themeColor)
                                }
                                Text(session.recordedAt.formatted(date: .abbreviated, time: .shortened))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Text(session.intensityLevel.localizedGuidance)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer(minLength: 0)
                        }

                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                            metricBox(
                                title: String(localized: "session.metric.total_coughs"),
                                value: "\(session.totalCoughCount)"
                            )
                            metricBox(
                                title: String(localized: "session.metric.coughs_per_hour"),
                                value: session.isShortRecording ? "—" : String(format: "%.1f", session.coughsPerHour)
                            )
                            metricBox(
                                title: String(localized: "session.metric.cough_bouts"),
                                value: "\(session.coughBoutCount)"
                            )
                            metricBox(
                                title: String(localized: "session.metric.peak_hour"),
                                value: session.formattedPeakHourRange ?? "—"
                            )
                        }

                        if session.isShortRecording {
                            Label(String(localized: "session.short_recording_notice"), systemImage: "info.circle")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        if session.interruptionCount > 0 {
                            Label(
                                String(localized: "session.interruption_notice \(session.interruptionCount)"),
                                systemImage: "exclamationmark.triangle.fill"
                            )
                            .font(.caption2)
                            .foregroundStyle(.orange)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .padding()
                    .background(Color(.secondarySystemGroupedBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 16))

                    // 2. 時間帯別せき回数グラフ（医師に「何時台に咳が集中したか」を見せるグラフ）
                    if !hourlyBuckets.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text(String(localized: "session.hourly_chart.title"))
                                    .font(.headline)
                                Spacer()
                                Text(String(localized: "session.hourly_chart.legend"))
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }

                            Chart(hourlyBuckets) { bucket in
                                BarMark(
                                    x: .value("Hour", bucket.hourLabel),
                                    y: .value("Coughs", bucket.count)
                                )
                                .foregroundStyle(bucket.boutEventCount > 0 ? Color.red.opacity(0.85) : Color.teal)
                                .cornerRadius(4)
                            }
                            .frame(height: 155)
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(String(localized: "session.hourly_chart.title"))
                            .accessibilityValue({
                                let peakText = session.formattedPeakHourRange ?? "—"
                                return String(localized: "session.hourly_chart.a11y \(session.totalCoughCount) \(peakText)")
                            }())
                        }
                        .padding()
                        .background(Color(.secondarySystemGroupedBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                    }

                    // 3. 診察時サポート：医師向け A4 PDF レポート共有 ＆ 録音全体再生
                    if !session.isSimulated, let pdfURL = pdfReportURL {
                        ShareLink(item: pdfURL) {
                            Label(String(localized: "pdf.report.share_for_doctor"), systemImage: "doc.richtext.fill")
                                .font(.subheadline.bold())
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 4)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.indigo)
                    }

                    if let url = audioURL, FileManager.default.fileExists(atPath: url.path) {
                        Button {
                            do {
                                try recorderService.togglePlayback(url: url)
                            } catch {
                                playbackError = error.localizedDescription
                            }
                        } label: {
                            Label(
                                recorderService.isPlaying && recorderService.activeEventID == nil
                                    ? String(localized: "session.button.stop_playback")
                                    : String(localized: "session.button.play_full"),
                                systemImage: recorderService.isPlaying && recorderService.activeEventID == nil
                                    ? "stop.circle.fill"
                                    : "play.circle"
                            )
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .disabled(recorderService.isRecording)
                    }

                    // 4. 検出されたせきイベント一覧（タップで2秒前から前後クリップ自動再生）
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text(String(localized: "session.events.title"))
                                .font(.headline)
                            Spacer()
                            if let url = audioURL, FileManager.default.fileExists(atPath: url.path) {
                                Text(String(localized: "session.events.tap_to_play_clip"))
                                    .font(.caption2)
                                    .foregroundStyle(.teal)
                            }
                        }

                        if session.events.isEmpty {
                            Text(String(localized: "session.events.empty"))
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        } else {
                            let hasAudioFile = audioURL.map { FileManager.default.fileExists(atPath: $0.path) } ?? false
                            LazyVStack(spacing: 6) {
                                ForEach(session.events) { event in
                                    let isThisPlaying = recorderService.isPlaying && recorderService.activeEventID == event.id
                                    Button {
                                        guard hasAudioFile, let url = audioURL else { return }
                                        do {
                                            let seekStart = max(0, session.analysisStartOffsetInFile + event.startOffsetSeconds - 2.0)
                                            let clipDuration = max(6.0, min(14.0, event.durationSeconds + 5.0))
                                            try recorderService.play(
                                                url: url,
                                                startingAt: seekStart,
                                                clipDuration: clipDuration,
                                                eventID: event.id
                                            )
                                        } catch {
                                            playbackError = error.localizedDescription
                                        }
                                    } label: {
                                        HStack(spacing: 10) {
                                            Image(systemName: event.isPartOfBout ? "waveform.badge.exclamationmark" : "waveform")
                                                .foregroundStyle(event.isPartOfBout ? .red : .teal)
                                                .frame(width: 24)

                                            VStack(alignment: .leading, spacing: 2) {
                                                HStack(spacing: 6) {
                                                    Text(formatRealClockTime(event.startOffsetSeconds))
                                                        .font(.subheadline.bold().monospacedDigit())
                                                        .foregroundStyle(.primary)
                                                    if event.isPartOfBout {
                                                        Text(String(localized: "session.event.bout_badge"))
                                                            .font(.caption2.bold())
                                                            .padding(.horizontal, 6)
                                                            .padding(.vertical, 2)
                                                            .background(Color.red.opacity(0.14))
                                                            .foregroundStyle(.red)
                                                            .clipShape(Capsule())
                                                    }
                                                }
                                                Text(
                                                    String(
                                                        localized: "session.event.meta \(formatRelativeOffset(event.startOffsetSeconds)) \(Int((event.confidence * 100).rounded()))"
                                                    )
                                                )
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                            }

                                            Spacer()

                                            if hasAudioFile {
                                                Image(systemName: isThisPlaying ? "stop.circle.fill" : "play.circle.fill")
                                                    .foregroundStyle(isThisPlaying ? .red : .teal)
                                                    .font(.title3)
                                            }
                                        }
                                        .padding(.vertical, 4)
                                    }
                                    .buttonStyle(.plain)
                                    .disabled(!hasAudioFile || recorderService.isRecording)
                                    Divider()
                                }
                            }
                        }
                    }
                    .padding()
                    .background(Color(.secondarySystemGroupedBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 16))

                    // 5. 音量タイムライン全体図
                    if !session.normalizedLevels.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            Text(String(localized: "session.timeline.title"))
                                .font(.headline)

                            Chart(Array(session.normalizedLevels.enumerated()), id: \.offset) { index, level in
                                BarMark(
                                    x: .value("Segment", index),
                                    y: .value("Level", level)
                                )
                                .foregroundStyle(level > 0.58 ? Color.orange : Color.teal.opacity(0.65))
                            }
                            .chartYScale(domain: 0...1)
                            .chartXAxis(.hidden)
                            .frame(height: 110)
                        }
                        .padding()
                        .background(Color(.secondarySystemGroupedBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                    }

                    // 6. 室内環境・セルフケアタグ編集 ＆ 朝のひとことメモ
                    if !session.isSimulated {
                        CoughCareTagPicker(selectedTags: $editableTags)
                            .padding()
                            .background(Color(.secondarySystemGroupedBackground))
                            .clipShape(RoundedRectangle(cornerRadius: 16))
                            .onChange(of: editableTags) { _, newValue in
                                appState.updateAudioSessionTags(sessionID: session.id, tags: newValue)
                                refreshPDFReport()
                            }

                        VStack(alignment: .leading, spacing: 10) {
                            Text(String(localized: "session.journal.title"))
                                .font(.subheadline.bold())

                            HStack(spacing: 10) {
                                Text(String(localized: "session.journal.rating_label"))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Spacer()
                                ForEach(1...5, id: \.self) { star in
                                    Button {
                                        morningRating = (morningRating == star) ? nil : star
                                        saveJournalIfNeeded()
                                    } label: {
                                        Image(systemName: (morningRating ?? 0) >= star ? "star.fill" : "star")
                                            .font(.title3)
                                            .foregroundStyle((morningRating ?? 0) >= star ? .yellow : .gray.opacity(0.4))
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel("\(star) / 5")
                                }
                            }

                            TextField(String(localized: "session.journal.note_placeholder"), text: $noteText)
                                .textFieldStyle(.roundedBorder)
                                .focused($isNoteFocused)
                                .onChange(of: isNoteFocused) { _, focused in
                                    if !focused {
                                        saveJournalIfNeeded()
                                    }
                                }
                        }
                        .padding()
                        .background(Color(.secondarySystemGroupedBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                    }

                    // 7. シェアカード・テキスト共有
                    if !session.isSimulated {
                        if let cardImage = renderedShareCard {
                            ShareLink(
                                item: cardImage,
                                preview: SharePreview(
                                    String(localized: "share.card.title"),
                                    image: cardImage
                                )
                            ) {
                                Label(String(localized: "share.card.button"), systemImage: "photo.on.rectangle.angled")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.bordered)
                        }

                        ShareLink(item: shareSummaryText) {
                            Label(String(localized: "session.share.text_button"), systemImage: "square.and.arrow.up")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                    }

                    // 8. 医療免責事項 ＆ 医療情報サポートリンク
                    VStack(alignment: .leading, spacing: 8) {
                        Label(String(localized: "disclaimer.title"), systemImage: "exclamationmark.shield.fill")
                            .font(.caption.bold())
                            .foregroundStyle(.blue)
                        Text(String(localized: "disclaimer.banner"))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Button {
                            showMedicalSupport = true
                        } label: {
                            Label(String(localized: "disclaimer.open_medical_support"), systemImage: "book.closed.fill")
                                .font(.caption.bold())
                        }
                    }
                    .padding()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.blue.opacity(0.08))
                    .clipShape(RoundedRectangle(cornerRadius: 16))

                    // 9. 頻回せき（受診優先）でない場合のみ室内環境・のど保湿セルフケア用品を案内（1.4.1配慮）
                    if session.intensityLevel != .frequent {
                        CoughCareGoodsSection()
                    }

                    // 10. 姉妹アプリ『睡眠時無呼吸チェック』への相互送客
                    Button {
                        showSleepApneaOverlay = true
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "bed.double.circle.fill")
                                .font(.title2)
                                .foregroundStyle(.indigo)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(String(localized: "crosspromo.apnea.title"))
                                    .font(.subheadline.bold())
                                    .foregroundStyle(.primary)
                                Text(String(localized: "crosspromo.apnea.desc"))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .multilineTextAlignment(.leading)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .padding()
                        .background(Color(.secondarySystemGroupedBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                    }
                    .buttonStyle(.plain)
                    .appStoreOverlay(isPresented: $showSleepApneaOverlay) {
                        SKOverlay.AppConfiguration(appIdentifier: "6837932006", position: .bottom)
                    }
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle(String(localized: "session.title"))
            .navigationBarTitleDisplayMode(.inline)
            .safeAreaInset(edge: .bottom) {
                if !recorderService.isRecording {
                    AdBannerView()
                }
            }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(String(localized: "common.close")) {
                        dismiss()
                    }
                }
            }
            .sheet(isPresented: $showMedicalSupport) {
                NavigationStack {
                    MedicalSupportView(showCloseButton: true)
                }
            }
            .onAppear {
                editableTags = session.tags
                morningRating = session.morningRating
                noteText = session.note
                renderShareCardImage()
                refreshPDFReport()

                if !hasCountedReviewTrigger,
                   !session.isSimulated,
                   session.intensityLevel != .frequent {
                    hasCountedReviewTrigger = true
                    shouldAskReviewOnDismiss = ReviewPromptService.recordActionAndShouldPrompt()
                }
            }
            .task {
                if !session.isSimulated {
                    await adService.preloadMorningInterstitialIfNeeded(
                        isFeatureUnlocked: plusService.isFeatureUnlocked,
                        isRecording: recorderService.isRecording
                    )
                }
            }
            .onDisappear {
                saveJournalIfNeeded()
                recorderService.stopPlayback()
                if shouldAskReviewOnDismiss {
                    requestReview()
                } else if !session.isSimulated {
                    adService.presentMorningInterstitialIfEligible(
                        isFeatureUnlocked: plusService.isFeatureUnlocked,
                        isRecording: recorderService.isRecording
                    )
                }
            }
            .alert(
                String(localized: "common.error"),
                isPresented: Binding(
                    get: { playbackError != nil },
                    set: { if !$0 { playbackError = nil } }
                )
            ) {
                Button(String(localized: "common.ok"), role: .cancel) {}
            } message: {
                Text(playbackError ?? "")
            }
        }
    }

    private func metricBox(title: String, value: String) -> some View {
        VStack(spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Text(value)
                .font(.title3.bold().monospacedDigit())
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .padding(.horizontal, 6)
        .background(Color(.tertiarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private func saveJournalIfNeeded() {
        guard !session.isSimulated else { return }
        appState.updateAudioSessionJournal(
            sessionID: session.id,
            morningRating: morningRating,
            note: noteText
        )
        refreshPDFReport()
    }

    private func refreshPDFReport() {
        guard !session.isSimulated else { return }
        pdfReportURL = ReportExportService.generateDoctorReportPDF(
            screenings: appState.screenings,
            audioSessions: appState.audioSessions,
            includeExtendedSessions: plusService.isFeatureUnlocked
        )
    }

    private func renderShareCardImage() {
        guard !session.isSimulated else { return }
        let card = ShareableResultCard(
            dateText: session.recordedAt.formatted(date: .abbreviated, time: .omitted),
            totalCoughs: session.totalCoughCount,
            coughBouts: session.coughBoutCount,
            peakHourText: session.formattedPeakHourRange ?? "—",
            level: session.intensityLevel
        )
        let renderer = ImageRenderer(content: card)
        renderer.scale = 3.0
        if let uiImage = renderer.uiImage {
            renderedShareCard = Image(uiImage: uiImage)
        }
    }

    private func formatRealClockTime(_ offsetSeconds: TimeInterval) -> String {
        let actualDate = session.recordedAt.addingTimeInterval(offsetSeconds)
        return actualDate.formatted(date: .omitted, time: .standard)
    }

    private func formatRelativeOffset(_ offsetSeconds: TimeInterval) -> String {
        let total = max(0, Int(offsetSeconds))
        let h = total / 3600
        let m = (total % 3600) / 60
        let s = total % 60
        return String(format: "+%02d:%02d:%02d", h, m, s)
    }
}
