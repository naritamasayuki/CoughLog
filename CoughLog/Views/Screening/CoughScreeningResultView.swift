import SwiftUI

/// せき傾向セルフチェックの整理結果・受診相談ガイド・免責＆医療情報サポートシート
struct CoughScreeningResultView: View {
    @Environment(\.dismiss) private var dismiss
    let result: CoughScreeningResult
    var onStartNightMonitor: (() -> Void)? = nil

    @State private var showMedicalSupport = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    // 受診相談目安サマリー
                    VStack(alignment: .leading, spacing: 14) {
                        HStack(spacing: 16) {
                            ScoreGaugeView(
                                title: String(localized: "screening.result.score_label"),
                                score: result.symptomScore,
                                maxScore: CoughScreeningCalculator.maxSymptomScore,
                                color: result.urgencyLevel.themeColor
                            )

                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Image(systemName: result.urgencyLevel.symbolName)
                                        .foregroundStyle(result.urgencyLevel.themeColor)
                                    Text(result.urgencyLevel.localizedTitle)
                                        .font(.headline)
                                        .foregroundStyle(result.urgencyLevel.themeColor)
                                }
                                Text(result.date.formatted(date: .abbreviated, time: .shortened))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 0)
                        }

                        Text(result.urgencyLevel.localizedRecommendation)
                            .font(.subheadline)
                            .foregroundStyle(.primary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding()
                    .background(Color(.secondarySystemGroupedBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 16))

                    // 要注意サインが選択された場合の最優先警告カード
                    if !result.redFlags.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Label(String(localized: "screening.result.redflag_warning_title"), systemImage: "cross.case.fill")
                                .font(.subheadline.bold())
                                .foregroundStyle(.red)
                            ForEach(result.redFlags) { flag in
                                Text("• \(flag.localizedTitle)")
                                    .font(.caption)
                                    .foregroundStyle(.primary)
                            }
                            Text(String(localized: "screening.result.redflag_warning_body"))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .padding()
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.red.opacity(0.1))
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                    }

                    // 診察時に医師へ伝える整理メモ
                    VStack(alignment: .leading, spacing: 10) {
                        Text(String(localized: "screening.result.doctor_memo_title"))
                            .font(.headline)

                        labeledRow(
                            label: String(localized: "screening.result.duration_label"),
                            value: result.durationCategory.localizedTitle
                        )
                        labeledRow(
                            label: String(localized: "screening.result.timing_label"),
                            value: result.timingPattern.localizedTitle
                        )
                        labeledRow(
                            label: String(localized: "screening.result.triggers_label"),
                            value: result.triggers.isEmpty
                                ? String(localized: "common.none")
                                : result.triggers.map(\.localizedTitle).joined(separator: " / ")
                        )
                    }
                    .padding()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(.secondarySystemGroupedBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 16))

                    // 今夜の夜間せき録音へ進む導線
                    if let onStartNightMonitor {
                        Button {
                            onStartNightMonitor()
                        } label: {
                            Label(String(localized: "screening.result.start_night_monitor"), systemImage: "waveform.and.mic")
                                .font(.headline)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 6)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.teal)
                    }

                    // 医療免責事項ボックス ＆ 医療情報サポート・出典ボタン
                    VStack(alignment: .leading, spacing: 8) {
                        Label(String(localized: "disclaimer.title"), systemImage: "exclamationmark.shield.fill")
                            .font(.subheadline.bold())
                            .foregroundStyle(.blue)
                        Text(String(localized: "screening.result.disclaimer_body"))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)

                        Button {
                            showMedicalSupport = true
                        } label: {
                            Label(String(localized: "disclaimer.open_medical_support"), systemImage: "books.vertical.fill")
                                .font(.caption.bold())
                        }
                        .padding(.top, 2)
                    }
                    .padding()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.blue.opacity(0.08))
                    .clipShape(RoundedRectangle(cornerRadius: 16))

                    // 早めの医療機関受診推奨でない場合のみ一般セルフケア用品を表示（1.4.1配慮）
                    if result.urgencyLevel != .promptMedicalVisit {
                        CoughCareGoodsSection()
                    }
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle(String(localized: "screening.result.nav_title"))
            .navigationBarTitleDisplayMode(.inline)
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
        }
    }

    private func labeledRow(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.caption.bold())
                .foregroundStyle(.secondary)
            Text(value)
                .font(.subheadline)
                .foregroundStyle(.primary)
        }
    }
}
