import SwiftUI

/// 识物学词卡片：展示物品的巴西葡语名称、阴阳性、拼读、地道例句与发音
struct ObjectCardView: View {
    let item: RecognizedObjectItem
    let isSaved: Bool
    let onSave: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.namePtBr)
                        .font(.title2.bold())
                        .foregroundStyle(.primary)

                    HStack(spacing: 8) {
                        if !item.gender.isEmpty {
                            Text(item.gender)
                                .font(.caption.weight(.semibold))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Color.accentColor.opacity(0.15))
                                .foregroundStyle(Color.accentColor)
                                .clipShape(Capsule())
                        }
                        if !item.pluralPtBr.isEmpty {
                            Text("复数: \(item.pluralPtBr)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                Spacer()

                Button(action: onSave) {
                    Label(isSaved ? "已收藏" : "加笔记", systemImage: isSaved ? "bookmark.fill" : "bookmark")
                        .font(.caption.weight(.semibold))
                }
                .buttonStyle(.borderedProminent)
                .tint(isSaved ? .gray : .accentColor)
                .controlSize(.small)
                .disabled(isSaved)
            }

            Text(item.meaningZh)
                .font(.title3.weight(.semibold))

            PtBrAudioButtons(
                text: item.namePtBr,
                keyPrefix: "obj_\(item.id.uuidString)"
            )

            if !item.pronunciationTipZh.isEmpty {
                Label("发音提示：\(item.pronunciationTipZh)", systemImage: "mouth")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            if !item.usageNoteZh.isEmpty {
                Label("巴葡用法：\(item.usageNoteZh)", systemImage: "globe.americas.fill")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            if !item.examplePtBr.isEmpty {
                Divider()
                VStack(alignment: .leading, spacing: 6) {
                    Text("地道例句")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Text(item.examplePtBr)
                        .font(.body.weight(.medium))
                    if !item.exampleZh.isEmpty {
                        Text(item.exampleZh)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    PtBrAudioButtons(
                        text: item.examplePtBr,
                        keyPrefix: "obj_ex_\(item.id.uuidString)",
                        compact: true
                    )
                }
            }
        }
        .padding(16)
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }
}
