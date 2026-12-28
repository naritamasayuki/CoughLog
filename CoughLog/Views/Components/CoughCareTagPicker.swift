import SwiftUI

/// 就寝時の室内環境・セルフケア・誘因タグを選択するピッカー
struct CoughCareTagPicker: View {
    @Binding var selectedTags: [CoughCareTag]

    private let columns = [
        GridItem(.adaptive(minimum: 138), spacing: 8)
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(String(localized: "tags.picker.title"))
                    .font(.subheadline.bold())
                Text(String(localized: "tags.picker.subtitle"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(CoughCareTag.allCases) { tag in
                    let isSelected = selectedTags.contains(tag)
                    Button {
                        toggle(tag)
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: tag.symbolName)
                                .font(.caption)
                            Text(tag.localizedTitle)
                                .font(.caption.bold())
                                .lineLimit(1)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .background(isSelected ? Color.blue.opacity(0.16) : Color(.tertiarySystemGroupedBackground))
                        .foregroundStyle(isSelected ? .blue : .primary)
                        .overlay(
                            RoundedRectangle(cornerRadius: 10)
                                .stroke(isSelected ? Color.blue : Color.clear, lineWidth: 1.5)
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func toggle(_ tag: CoughCareTag) {
        if let idx = selectedTags.firstIndex(of: tag) {
            selectedTags.remove(at: idx)
        } else {
            selectedTags.append(tag)
        }
    }
}
