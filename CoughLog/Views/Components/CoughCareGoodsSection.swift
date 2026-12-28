import SwiftUI

/// 寝室環境・のど保湿セルフケア用品の紹介セクション（PR表記および非医療免責付き）
struct CoughCareGoodsSection: View {
    var body: some View {
        if AmazonAffiliateService.isAvailable() {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Text("PR")
                        .font(.caption2.bold())
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.orange.opacity(0.2))
                        .foregroundStyle(.orange)
                        .clipShape(RoundedRectangle(cornerRadius: 4))

                    Text(String(localized: "goods.section.title"))
                        .font(.headline)
                    Spacer()
                }

                Text(String(localized: "goods.section.subtitle"))
                    .font(.caption)
                    .foregroundStyle(.secondary)

                VStack(spacing: 8) {
                    ForEach(CoughCareGood.allCases) { good in
                        if let url = AmazonAffiliateService.searchURL(for: good) {
                            Link(destination: url) {
                                HStack(spacing: 12) {
                                    Image(systemName: good.symbolName)
                                        .font(.title3)
                                        .foregroundStyle(.blue)
                                        .frame(width: 30)

                                    VStack(alignment: .leading, spacing: 2) {
                                        HStack(spacing: 6) {
                                            Text(good.localizedTitle)
                                                .font(.subheadline.bold())
                                                .foregroundStyle(.primary)
                                            Text("PR")
                                                .font(.system(size: 9, weight: .bold))
                                                .padding(.horizontal, 4)
                                                .padding(.vertical, 1)
                                                .background(Color.secondary.opacity(0.15))
                                                .foregroundStyle(.secondary)
                                                .clipShape(RoundedRectangle(cornerRadius: 3))
                                        }
                                        Text(good.localizedDescription)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                            .multilineTextAlignment(.leading)
                                    }

                                    Spacer()
                                    Image(systemName: "arrow.up.right.square")
                                        .font(.subheadline)
                                        .foregroundStyle(.blue)
                                }
                                .padding(10)
                                .background(Color(.tertiarySystemGroupedBackground))
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                            }
                        }
                    }
                }

                Text(String(localized: "goods.section.pr_disclaimer_affiliate"))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding()
            .background(Color(.secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 16))
        }
    }
}
