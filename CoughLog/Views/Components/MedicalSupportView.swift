import SwiftUI

/// 医療情報のサポート・免責事項詳細・公的機関／専門学会の参考資料（出典）一覧画面（Apple Guideline 1.4.1 対応）
struct MedicalSupportView: View {
    @Environment(\.dismiss) private var dismiss
    var showCloseButton: Bool = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                // 1. 医療免責事項の明確な宣言
                VStack(alignment: .leading, spacing: 10) {
                    Label(String(localized: "medical.disclaimer.section_title"), systemImage: "exclamationmark.shield.fill")
                        .font(.headline)
                        .foregroundStyle(.blue)

                    Text(String(localized: "medical.disclaimer.detail_body"))
                        .font(.subheadline)
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding()
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.blue.opacity(0.08))
                .clipShape(RoundedRectangle(cornerRadius: 16))

                // 2. 速やかに医療機関を受診すべきサイン（レッドフラッグ警告）
                VStack(alignment: .leading, spacing: 10) {
                    Label(String(localized: "medical.redflags.title"), systemImage: "cross.case.fill")
                        .font(.headline)
                        .foregroundStyle(.red)

                    Text(String(localized: "medical.redflags.intro"))
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    VStack(alignment: .leading, spacing: 6) {
                        bulletRow(text: String(localized: "medical.redflags.item1"), color: .red)
                        bulletRow(text: String(localized: "medical.redflags.item2"), color: .red)
                        bulletRow(text: String(localized: "medical.redflags.item3"), color: .red)
                        bulletRow(text: String(localized: "medical.redflags.item4"), color: .red)
                    }
                }
                .padding()
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.red.opacity(0.08))
                .clipShape(RoundedRectangle(cornerRadius: 16))

                // 3. 診察時に医師へ伝えると役立つ情報（受診準備サポート）
                VStack(alignment: .leading, spacing: 10) {
                    Label(String(localized: "medical.doctor_tips.title"), systemImage: "stethoscope")
                        .font(.headline)
                        .foregroundStyle(.teal)

                    Text(String(localized: "medical.doctor_tips.intro"))
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    VStack(alignment: .leading, spacing: 8) {
                        bulletRow(text: String(localized: "medical.doctor_tips.item1"), color: .teal)
                        bulletRow(text: String(localized: "medical.doctor_tips.item2"), color: .teal)
                        bulletRow(text: String(localized: "medical.doctor_tips.item3"), color: .teal)
                        bulletRow(text: String(localized: "medical.doctor_tips.item4"), color: .teal)
                    }
                }
                .padding()
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(.secondarySystemGroupedBackground))
                .clipShape(RoundedRectangle(cornerRadius: 16))

                // 4. 音声検出技術の仕組みと限界に関する説明
                VStack(alignment: .leading, spacing: 8) {
                    Label(String(localized: "medical.methodology.title"), systemImage: "waveform.badge.magnifyingglass")
                        .font(.headline)

                    Text(String(localized: "medical.methodology.body"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding()
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(.secondarySystemGroupedBackground))
                .clipShape(RoundedRectangle(cornerRadius: 16))

                // 5. 公的機関・専門学会の参考資料・医療情報源リンク（出典明記）
                VStack(alignment: .leading, spacing: 12) {
                    Label(String(localized: "medical.references.title"), systemImage: "books.vertical.fill")
                        .font(.headline)

                    Text(String(localized: "medical.references.subtitle"))
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    ForEach(MedicalReferenceCatalog.officialSources) { source in
                        if let url = source.url {
                            Link(destination: url) {
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack {
                                        Text(source.localizedOrganization)
                                            .font(.caption.bold())
                                            .foregroundStyle(.blue)
                                        Spacer()
                                        Image(systemName: "arrow.up.right.square")
                                            .font(.caption)
                                            .foregroundStyle(.blue)
                                    }
                                    Text(source.localizedTitle)
                                        .font(.subheadline.bold())
                                        .foregroundStyle(.primary)
                                        .multilineTextAlignment(.leading)
                                    Text(source.localizedSummary)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .multilineTextAlignment(.leading)
                                    Text(source.urlString)
                                        .font(.caption2)
                                        .foregroundStyle(.tertiary)
                                        .lineLimit(1)
                                }
                                .padding(12)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(Color(.tertiarySystemGroupedBackground))
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                            }
                        }
                    }
                }
                .padding()
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(.secondarySystemGroupedBackground))
                .clipShape(RoundedRectangle(cornerRadius: 16))
            }
            .padding()
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(String(localized: "medical.nav_title"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if showCloseButton {
                ToolbarItem(placement: .confirmationAction) {
                    Button(String(localized: "common.close")) {
                        dismiss()
                    }
                }
            }
        }
    }

    private func bulletRow(text: String, color: Color) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Circle()
                .fill(color)
                .frame(width: 6, height: 6)
                .padding(.top, 6)
            Text(text)
                .font(.caption)
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
