import SwiftUI

/// 円形プログレス付きのスコアゲージコンポーネント
struct ScoreGaugeView: View {
    let title: String
    let score: Int
    let maxScore: Int
    let color: Color

    private var progress: Double {
        guard maxScore > 0 else { return 0 }
        return min(1.0, max(0.0, Double(score) / Double(maxScore)))
    }

    var body: some View {
        VStack(spacing: 6) {
            ZStack {
                Circle()
                    .stroke(color.opacity(0.18), lineWidth: 10)
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(color, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                VStack(spacing: 0) {
                    Text("\(score)")
                        .font(.title2.bold().monospacedDigit())
                    Text("/\(maxScore)")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: 82, height: 82)

            Text(title)
                .font(.caption.bold())
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue("\(score) / \(maxScore)")
    }
}
