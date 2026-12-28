import Charts
import SwiftUI

/// 夜間せき録音ログ・セルフチェック履歴・推移グラフ・医師向け A4 PDF レポート出力画面
struct HistoryView: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var recorderService: AudioRecorderService
    @EnvironmentObject private var plusService: PlusEntitlementService

    /// 0: 夜間録音ログ（初期表示）, 1: セルフチェック履歴
    @State private var selectedSegment = 0
    @State private var selectedSession: CoughAudioSession?
    @State private var selectedScreening: CoughScreeningResult?
    @State private var showPlusPaywall = false
    @State private var lastDismissedWasFrequent = false
    @State private var pdfReportURL: URL?

    private var realSessions: [CoughAudioSession] {
        appState.audioSessions.filter { !$0.isSimulated }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("", selection: $selectedSegment) {
                    Text(String(localized: "history.segment.audio")).tag(0)
                    Text(String(localized: "history.segment.screening")).tag(1)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                .padding(.top, 12)
                .padding(.bottom, 8)

                // 医師向け A4 PDF レポート出力バナー
                if !realSessions.isEmpty || !appState.screenings.isEmpty,
                   let pdfURL = pdfReportURL {
                    HStack(spacing: 12) {
                        Image(systemName: "doc.richtext.fill")
                            .font(.title3)
                            .foregroundStyle(.indigo)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(String(localized: "pdf.report.card_title"))
                                .font(.subheadline.bold())
                            Text(String(localized: "pdf.report.card_subtitle"))
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        ShareLink(item: pdfURL) {
                            Text(String(localized: "pdf.report.short_button"))
                                .font(.caption.bold())
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(Color.indigo)
                                .foregroundStyle(.white)
                                .clipShape(Capsule())
                        }
                    }
                    .padding(12)
                    .background(Color(.secondarySystemGroupedBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                    .padding(.horizontal)
                    .padding(.bottom, 8)
                }

                if selectedSegment == 0 {
                    audioHistoryContent
                } else {
                    screeningHistoryContent
                }
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle(String(localized: "history.title"))
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    if let url = pdfReportURL, (!realSessions.isEmpty || !appState.screenings.isEmpty) {
                        ShareLink(item: url) {
                            Label(String(localized: "pdf.report.short_button"), systemImage: "square.and.arrow.up")
                        }
                    }
                }
            }
            .onAppear {
                refreshPDFReport()
            }
            .onChange(of: appState.audioSessions) { _, _ in
                refreshPDFReport()
            }
            .onChange(of: appState.screenings) { _, _ in
                refreshPDFReport()
            }
            .onChange(of: plusService.isFeatureUnlocked) { _, _ in
                refreshPDFReport()
            }
            .safeAreaInset(edge: .bottom) {
                AdBannerView()
            }
            .sheet(item: $selectedSession, onDismiss: {
                if !lastDismissedWasFrequent,
                   plusService.shouldShowPostThirdNightPrompt(realSessionCount: realSessions.count) {
                    showPlusPaywall = true
                }
            }) { session in
                SessionDetailView(session: session, recorderService: recorderService)
                    .onAppear {
                        lastDismissedWasFrequent = (session.intensityLevel == .frequent)
                    }
            }
            .sheet(item: $selectedScreening) { item in
                CoughScreeningResultView(result: item)
            }
            .sheet(isPresented: $showPlusPaywall) {
                PlusPaywallView()
            }
        }
    }

    @ViewBuilder
    private var audioHistoryContent: some View {
        if appState.audioSessions.isEmpty {
            ContentUnavailableView(
                String(localized: "history.empty.audio.title"),
                systemImage: "waveform.and.mic",
                description: Text(String(localized: "history.empty.audio.desc"))
            )
        } else {
            List {
                // 複数夜の総せき回数推移グラフ
                if realSessions.count >= 2 {
                    Section(String(localized: "history.chart.cough_trend")) {
                        Chart(realSessions.reversed()) { session in
                            BarMark(
                                x: .value("Date", session.recordedAt),
                                y: .value("Coughs", session.totalCoughCount)
                            )
                            .foregroundStyle(session.intensityLevel.themeColor)
                        }
                        .frame(height: 150)
                        .padding(.vertical, 8)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(String(localized: "history.chart.cough_trend"))
                    }
                }

                // 室内環境・セルフケアタグ別の比較分析
                let tagStats = RemedyAnalyticsService.analyze(sessions: appState.audioSessions)
                if !tagStats.isEmpty {
                    let displayedStats = plusService.isFeatureUnlocked ? tagStats : Array(tagStats.prefix(1))
                    Section(String(localized: "history.analytics.remedies_title")) {
                        if plusService.isTrialActive && !plusService.isPlus {
                            Label(String(localized: "plus.trial.active_badge"), systemImage: "clock.fill")
                                .font(.caption)
                                .foregroundStyle(.orange)
                        }
                        ForEach(displayedStats) { stat in
                            HStack {
                                Image(systemName: stat.tag.symbolName)
                                    .foregroundStyle(.teal)
                                    .frame(width: 22)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(stat.tag.localizedTitle)
                                        .font(.subheadline.bold())
                                    Text(
                                        String(
                                            localized: "history.analytics.avg_score \(Int(stat.averageScoreWithTag.rounded())) \(stat.sessionCount)"
                                        )
                                    )
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                }
                                Spacer()
                                if let delta = stat.scoreDelta {
                                    let rounded = Int(delta.rounded())
                                    let sign = rounded > 0 ? "+" : ""
                                    Text("\(sign)\(rounded)")
                                        .font(.subheadline.bold().monospacedDigit())
                                        .foregroundStyle(rounded < 0 ? .green : (rounded > 0 ? .red : .secondary))
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background(
                                            (rounded < 0 ? Color.green : (rounded > 0 ? Color.red : Color.gray))
                                                .opacity(0.14)
                                        )
                                        .clipShape(Capsule())
                                }
                            }
                        }
                        if !plusService.isFeatureUnlocked && tagStats.count > 1 {
                            Button {
                                showPlusPaywall = true
                            } label: {
                                HStack {
                                    Image(systemName: "lock.fill")
                                        .foregroundStyle(.orange)
                                    Text(String(localized: "plus.remedy.unlock_all \(tagStats.count)"))
                                        .font(.subheadline.bold())
                                        .foregroundStyle(.primary)
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }

                // 録音セッション一覧
                Section(String(localized: "history.list.audio_section")) {
                    ForEach(appState.audioSessions) { session in
                        Button {
                            selectedSession = session
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: session.intensityLevel.symbolName)
                                    .foregroundStyle(session.intensityLevel.themeColor)
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack(spacing: 6) {
                                        Text(session.recordedAt.formatted(date: .abbreviated, time: .shortened))
                                            .font(.subheadline.bold())
                                            .foregroundStyle(.primary)
                                        if let peak = session.formattedPeakHourRange {
                                            Text(peak)
                                                .font(.caption2.monospacedDigit())
                                                .padding(.horizontal, 6)
                                                .padding(.vertical, 2)
                                                .background(Color.teal.opacity(0.14))
                                                .foregroundStyle(.teal)
                                                .clipShape(Capsule())
                                        }
                                    }
                                    Text(
                                        String(
                                            localized: "history.audio.row_summary \(session.totalCoughCount) \(session.coughBoutCount)"
                                        )
                                    )
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.caption)
                                    .foregroundStyle(.tertiary)
                            }
                        }
                    }
                    .onDelete { offsets in
                        appState.deleteAudioSession(at: offsets)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var screeningHistoryContent: some View {
        if appState.screenings.isEmpty {
            ContentUnavailableView(
                String(localized: "history.empty.screening.title"),
                systemImage: "checklist",
                description: Text(String(localized: "history.empty.screening.desc"))
            )
        } else {
            List {
                Section(String(localized: "history.list.screening_section")) {
                    ForEach(appState.screenings) { item in
                        Button {
                            selectedScreening = item
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: item.urgencyLevel.symbolName)
                                    .foregroundStyle(item.urgencyLevel.themeColor)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(item.urgencyLevel.localizedTitle)
                                        .font(.subheadline.bold())
                                        .foregroundStyle(.primary)
                                    Text(item.date.formatted(date: .abbreviated, time: .shortened))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text("\(item.symptomScore)/\(CoughScreeningCalculator.maxSymptomScore)")
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .onDelete { offsets in
                        appState.deleteScreening(at: offsets)
                    }
                }
            }
        }
    }

    private func refreshPDFReport() {
        guard !realSessions.isEmpty || !appState.screenings.isEmpty else {
            pdfReportURL = nil
            return
        }
        pdfReportURL = ReportExportService.generateDoctorReportPDF(
            screenings: appState.screenings,
            audioSessions: appState.audioSessions,
            includeExtendedSessions: plusService.isFeatureUnlocked
        )
    }
}
