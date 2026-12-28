import SwiftUI

/// 初回起動時にアプリの中心価値（夜間せき自動カウント・医師向け音声＆PDF・医療免責事項）を案内するオンボーディング
struct OnboardingView: View {
    @Environment(\.dismiss) private var dismiss
    let onStartMonitor: () -> Void
    @State private var currentPage = 0

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                TabView(selection: $currentPage) {
                    pageView(
                        symbol: "moon.zzz.fill",
                        color: .indigo,
                        title: String(localized: "onboarding.page1.title"),
                        body: String(localized: "onboarding.page1.body"),
                        extraBox: String(localized: "onboarding.page1.privacy_note")
                    )
                    .tag(0)

                    pageView(
                        symbol: "stethoscope",
                        color: .teal,
                        title: String(localized: "onboarding.page2.title"),
                        body: String(localized: "onboarding.page2.body"),
                        extraBox: String(localized: "onboarding.page2.bedside_checklist")
                    )
                    .tag(1)

                    pageView(
                        symbol: "exclamationmark.shield.fill",
                        color: .blue,
                        title: String(localized: "onboarding.page3.title"),
                        body: String(localized: "onboarding.page3.body"),
                        extraBox: String(localized: "disclaimer.banner")
                    )
                    .tag(2)
                }
                .tabViewStyle(.page(indexDisplayMode: .always))

                Button {
                    if currentPage < 2 {
                        withAnimation {
                            currentPage += 1
                        }
                    } else {
                        onStartMonitor()
                        dismiss()
                    }
                } label: {
                    Text(
                        currentPage < 2
                            ? String(localized: "onboarding.next")
                            : String(localized: "onboarding.start_tonight")
                    )
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .padding(.horizontal, 24)
                .padding(.bottom, 16)
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(String(localized: "onboarding.skip")) {
                        dismiss()
                    }
                }
            }
        }
    }

    private func pageView(
        symbol: String,
        color: Color,
        title: String,
        body: String,
        extraBox: String
    ) -> some View {
        ScrollView {
            VStack(spacing: 20) {
                Spacer(minLength: 16)
                ZStack {
                    Circle()
                        .fill(color.opacity(0.14))
                        .frame(width: 112, height: 112)
                    Image(systemName: symbol)
                        .font(.system(size: 46))
                        .foregroundStyle(color)
                }

                Text(title)
                    .font(.title2.bold())
                    .multilineTextAlignment(.center)

                Text(body)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)

                Text(extraBox)
                    .font(.caption)
                    .foregroundStyle(.primary)
                    .padding()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(.secondarySystemGroupedBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 14))
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 40)
        }
    }
}
