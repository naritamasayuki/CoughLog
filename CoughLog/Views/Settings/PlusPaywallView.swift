import StoreKit
import SwiftUI

/// 「せきレコ Plus」（広告非表示・全タグ対策比較・長期医師向けPDFレポート）アップグレード画面
struct PlusPaywallView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @EnvironmentObject private var plusService: PlusEntitlementService
    @EnvironmentObject private var adService: AdService
    @EnvironmentObject private var rewardedService: RewardedTrialService
    @EnvironmentObject private var recorderService: AudioRecorderService

    @State private var selectedProductID: String = PlusProducts.yearly
    @State private var legalDocument: LegalDocumentType?

    private static let appleStandardEULA = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 10) {
                            Image(systemName: "sparkles")
                                .font(.title2)
                                .foregroundStyle(.orange)
                            Text(String(localized: "plus.title"))
                                .font(.title2.bold())
                        }
                        Text(String(localized: "plus.subtitle"))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }

                    VStack(alignment: .leading, spacing: 12) {
                        featureRow(symbol: "rectangle.slash", color: .blue, key: "plus.feature.no_ads")
                        featureRow(symbol: "chart.bar.xaxis", color: .teal, key: "plus.feature.remedy_compare")
                        featureRow(symbol: "doc.richtext", color: .indigo, key: "plus.feature.extended_pdf")
                        featureRow(symbol: "person.2.fill", color: .purple, key: "plus.feature.family_share")
                    }
                    .padding()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(.secondarySystemGroupedBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 16))

                    if plusService.isPlus {
                        HStack(spacing: 8) {
                            Image(systemName: "checkmark.seal.fill")
                                .foregroundStyle(.green)
                            Text(String(localized: "plus.status.active"))
                                .font(.headline)
                        }
                        .padding()
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.green.opacity(0.12))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    } else {
                        planSelectionSection

                        if rewardedService.isReady && plusService.canClaimRewardedTrialToday && !recorderService.isRecording {
                            VStack(spacing: 6) {
                                Button {
                                    rewardedService.present(adService: adService, plusService: plusService)
                                    dismiss()
                                } label: {
                                    Label(String(localized: "plus.rewarded.button"), systemImage: "play.rectangle.fill")
                                        .frame(maxWidth: .infinity)
                                }
                                .buttonStyle(.bordered)
                                Text(String(localized: "plus.rewarded.note"))
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .multilineTextAlignment(.center)
                            }
                        }

                        Button(String(localized: "plus.restore")) {
                            Task {
                                await plusService.restorePurchases()
                                if plusService.isPlus {
                                    dismiss()
                                }
                            }
                        }
                        .font(.footnote)
                        .frame(maxWidth: .infinity)
                        .disabled(plusService.isPurchasing)
                    }

                    // 無料コア機能維持・非医療明記・利用規約/EULA・プライバシーポリシー（Apple 3.1.2 / 1.4.1 対応）
                    VStack(alignment: .leading, spacing: 8) {
                        Text(String(localized: "plus.free_core_note"))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(String(localized: "plus.not_medical_note"))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(String(localized: "plus.subscription.disclaimer"))
                            .font(.caption2)
                            .foregroundStyle(.secondary)

                        HStack(spacing: 16) {
                            Button(String(localized: "legal.terms.title")) {
                                legalDocument = .termsOfUse
                            }
                            .font(.caption)

                            Button("Apple EULA") {
                                openURL(Self.appleStandardEULA)
                            }
                            .font(.caption)

                            Button(String(localized: "legal.privacy_policy.title")) {
                                legalDocument = .privacyPolicy
                            }
                            .font(.caption)
                        }
                        .padding(.top, 4)
                    }
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(String(localized: "common.close")) {
                        dismiss()
                    }
                }
            }
            .task {
                if plusService.products.isEmpty {
                    await plusService.loadProducts()
                }
                await rewardedService.preload(
                    adService: adService,
                    plusService: plusService,
                    isRecording: recorderService.isRecording
                )
            }
            .sheet(item: $legalDocument) { doc in
                LegalDocumentView(documentType: doc)
            }
            .alert(
                String(localized: "common.error"),
                isPresented: Binding(
                    get: { plusService.purchaseErrorMessage != nil },
                    set: { if !$0 { plusService.clearError() } }
                )
            ) {
                Button(String(localized: "common.ok"), role: .cancel) {}
            } message: {
                Text(plusService.purchaseErrorMessage ?? "")
            }
        }
    }

    @ViewBuilder
    private var planSelectionSection: some View {
        if plusService.isLoadingProducts {
            ProgressView()
                .frame(maxWidth: .infinity)
                .padding()
        } else if plusService.products.isEmpty {
            VStack(spacing: 10) {
                Text(String(localized: "plus.products.unavailable"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                Button(String(localized: "plus.products.reload")) {
                    Task { await plusService.loadProducts() }
                }
                .buttonStyle(.bordered)
            }
            .frame(maxWidth: .infinity)
            .padding()
            .background(Color(.secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 12))
        } else {
            VStack(spacing: 10) {
                ForEach(plusService.products, id: \.id) { product in
                    let isSelected = selectedProductID == product.id
                    Button {
                        selectedProductID = product.id
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text(product.displayName)
                                        .font(.subheadline.bold())
                                        .foregroundStyle(.primary)
                                    if product.id == PlusProducts.yearly {
                                        Text(String(localized: "plus.badge.best_value"))
                                            .font(.caption2.bold())
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(Color.orange.opacity(0.18))
                                            .foregroundStyle(.orange)
                                            .clipShape(Capsule())
                                    }
                                }
                                Text(product.description)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text(product.displayPrice)
                                .font(.headline.monospacedDigit())
                                .foregroundStyle(.primary)
                        }
                        .padding()
                        .background(Color(.secondarySystemGroupedBackground))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(isSelected ? Color.teal : Color.clear, lineWidth: 2)
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                    .buttonStyle(.plain)
                }

                if let selected = plusService.products.first(where: { $0.id == selectedProductID }) ?? plusService.products.first {
                    Button {
                        Task {
                            let ok = await plusService.purchase(selected)
                            if ok {
                                dismiss()
                            }
                        }
                    } label: {
                        HStack {
                            if plusService.isPurchasing {
                                ProgressView()
                                    .tint(.white)
                            }
                            Text(String(localized: "plus.purchase.cta \(selected.displayPrice)"))
                                .font(.headline)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.teal)
                    .disabled(plusService.isPurchasing)
                }
            }
        }
    }

    private func featureRow(symbol: String, color: Color, key: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: symbol)
                .foregroundStyle(color)
                .frame(width: 24)
            Text(String(localized: String.LocalizationValue(key)))
                .font(.subheadline)
        }
    }
}
