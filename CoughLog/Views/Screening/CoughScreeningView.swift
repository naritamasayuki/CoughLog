import SwiftUI

/// 受診準備用のせき傾向セルフチェック画面（非医療・オリジナル質問票、全項目明示選択式）
struct CoughScreeningView: View {
    @EnvironmentObject private var appState: AppState
    let onStartNightMonitor: () -> Void

    @State private var selectedDuration: CoughDurationCategory?
    @State private var selectedTiming: CoughTimingPattern?
    @State private var selectedTriggers: Set<CoughTriggerType> = []
    @State private var selectedRedFlags: Set<CoughRedFlagType> = []
    @State private var presentedResult: CoughScreeningResult?

    /// 必須の2項目（期間・時間帯）を選択するまで集計ボタンを無効化し、未入力誤判定を防ぐ
    private var canEvaluate: Bool {
        selectedDuration != nil && selectedTiming != nil
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    DisclaimerBanner()

                    // Q1: 継続期間（必須）
                    VStack(alignment: .leading, spacing: 10) {
                        Text(String(localized: "screening.q1.title"))
                            .font(.headline)
                        Text(String(localized: "screening.q1.subtitle"))
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        ForEach(CoughDurationCategory.allCases) { option in
                            selectableRadioRow(
                                title: option.localizedTitle,
                                isSelected: selectedDuration == option
                            ) {
                                selectedDuration = option
                            }
                        }
                    }
                    .padding()
                    .background(Color(.secondarySystemGroupedBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 16))

                    // Q2: 出やすい時間帯（必須）
                    VStack(alignment: .leading, spacing: 10) {
                        Text(String(localized: "screening.q2.title"))
                            .font(.headline)
                        Text(String(localized: "screening.q2.subtitle"))
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        ForEach(CoughTimingPattern.allCases) { option in
                            selectableRadioRow(
                                title: option.localizedTitle,
                                isSelected: selectedTiming == option
                            ) {
                                selectedTiming = option
                            }
                        }
                    }
                    .padding()
                    .background(Color(.secondarySystemGroupedBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 16))

                    // Q3: せきの特徴・誘因（任意複数選択）
                    VStack(alignment: .leading, spacing: 10) {
                        Text(String(localized: "screening.q3.title"))
                            .font(.headline)
                        Text(String(localized: "screening.q3.subtitle"))
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        ForEach(CoughTriggerType.allCases) { trigger in
                            selectableCheckRow(
                                title: trigger.localizedTitle,
                                isChecked: selectedTriggers.contains(trigger),
                                tint: .teal
                            ) {
                                toggleSet(&selectedTriggers, item: trigger)
                            }
                        }
                    }
                    .padding()
                    .background(Color(.secondarySystemGroupedBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 16))

                    // Q4: 早めの受診が推奨される要注意サイン（レッドフラッグ確認）
                    VStack(alignment: .leading, spacing: 10) {
                        Label(String(localized: "screening.q4.title"), systemImage: "cross.case.fill")
                            .font(.headline)
                            .foregroundStyle(.red)
                        Text(String(localized: "screening.q4.subtitle"))
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        ForEach(CoughRedFlagType.allCases) { flag in
                            selectableCheckRow(
                                title: flag.localizedTitle,
                                isChecked: selectedRedFlags.contains(flag),
                                tint: .red
                            ) {
                                toggleSet(&selectedRedFlags, item: flag)
                            }
                        }
                    }
                    .padding()
                    .background(Color(.secondarySystemGroupedBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 16))

                    Button {
                        evaluateAndSave()
                    } label: {
                        Label(String(localized: "screening.button.evaluate"), systemImage: "doc.text.magnifyingglass")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.teal)
                    .disabled(!canEvaluate)

                    if !canEvaluate {
                        Text(String(localized: "screening.button.require_selection_hint"))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .center)
                    }
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle(String(localized: "screening.title"))
            .safeAreaInset(edge: .bottom) {
                AdBannerView()
            }
            .sheet(item: $presentedResult) { result in
                CoughScreeningResultView(
                    result: result,
                    onStartNightMonitor: {
                        presentedResult = nil
                        onStartNightMonitor()
                    }
                )
            }
        }
    }

    private func evaluateAndSave() {
        guard let duration = selectedDuration, let timing = selectedTiming else { return }
        let result = CoughScreeningCalculator.evaluate(
            durationCategory: duration,
            timingPattern: timing,
            triggers: selectedTriggers,
            redFlags: selectedRedFlags
        )
        appState.addScreeningResult(result)
        presentedResult = result
    }

    private func toggleSet<T: Hashable>(_ set: inout Set<T>, item: T) {
        if set.contains(item) {
            set.remove(item)
        } else {
            set.insert(item)
        }
    }

    private func selectableRadioRow(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: isSelected ? "largecircle.fill.circle" : "circle")
                    .foregroundStyle(isSelected ? .teal : .secondary)
                Text(title)
                    .font(.subheadline)
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.leading)
                Spacer()
            }
            .padding(12)
            .background(isSelected ? Color.teal.opacity(0.12) : Color(.tertiarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
    }

    private func selectableCheckRow(title: String, isChecked: Bool, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: isChecked ? "checkmark.square.fill" : "square")
                    .foregroundStyle(isChecked ? tint : .secondary)
                Text(title)
                    .font(.subheadline)
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.leading)
                Spacer()
            }
            .padding(12)
            .background(isChecked ? tint.opacity(0.11) : Color(.tertiarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
    }
}
