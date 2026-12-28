import SwiftUI

/// ImageRenderer で画像化して家族やSNS・メモアプリへ共有できる夜間せきサマリーカード
struct ShareableResultCard: View {
    let dateText: String
    let totalCoughs: Int
    let coughBouts: Int
    let peakHourText: String
    let level: CoughIntensityLevel

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Image(systemName: "moon.stars.fill")
                    .foregroundStyle(.yellow)
                Text(String(localized: "app.display_name"))
                    .font(.headline.bold())
                    .foregroundStyle(.white)
                Spacer()
                Text(dateText)
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.85))
            }

            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(String(localized: "session.metric.total_coughs"))
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.8))
                    Text("\(totalCoughs)")
                        .font(.system(size: 36, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                }

                Divider()
                    .frame(height: 44)
                    .overlay(Color.white.opacity(0.3))

                VStack(alignment: .leading, spacing: 4) {
                    Text(String(localized: "session.metric.cough_bouts"))
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.8))
                    Text("\(coughBouts)")
                        .font(.title2.bold())
                        .foregroundStyle(.white)
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 4) {
                    Text(String(localized: "session.metric.peak_hour"))
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.8))
                    Text(peakHourText)
                        .font(.subheadline.bold().monospacedDigit())
                        .foregroundStyle(.white)
                }
            }

            Text(level.localizedTitle)
                .font(.caption.bold())
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(Color.white.opacity(0.2))
                .foregroundStyle(.white)
                .clipShape(Capsule())

            Text(String(localized: "share.card.disclaimer"))
                .font(.system(size: 10))
                .foregroundStyle(.white.opacity(0.75))
        }
        .padding(20)
        .frame(width: 340)
        .background(
            LinearGradient(
                colors: [
                    Color(red: 0.06, green: 0.14, blue: 0.36),
                    Color(red: 0.08, green: 0.42, blue: 0.66)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 20))
    }
}
