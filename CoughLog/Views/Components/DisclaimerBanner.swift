import SwiftUI

/// 医療機器ではない旨の免責事項を常時明記し、医療情報サポート（公的ガイドライン出典）へ1タップでアクセスできるバナー
struct DisclaimerBanner: View {
    @State private var showMedicalSupport = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "exclamationmark.shield.fill")
                    .foregroundStyle(.blue)
                    .font(.title3)

                VStack(alignment: .leading, spacing: 4) {
                    Text(String(localized: "disclaimer.title"))
                        .font(.caption.bold())
                        .foregroundStyle(.primary)

                    Text(String(localized: "disclaimer.banner"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Button {
                showMedicalSupport = true
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "book.closed.fill")
                    Text(String(localized: "disclaimer.open_medical_support"))
                    Image(systemName: "chevron.right")
                }
                .font(.caption.bold())
                .foregroundStyle(.blue)
            }
            .buttonStyle(.plain)
            .padding(.leading, 30)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.blue.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .sheet(isPresented: $showMedicalSupport) {
            NavigationStack {
                MedicalSupportView(showCloseButton: true)
            }
        }
    }
}
