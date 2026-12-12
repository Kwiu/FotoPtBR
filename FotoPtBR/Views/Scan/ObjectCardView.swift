import SwiftUI

/// 识物词汇卡片（DESIGN.md Utility Card）
struct ObjectCardView: View {
    let item: RecognizedObjectItem
    let isSaved: Bool
    let onSave: () -> Void

    private var metaLine: String {
        [item.gender, item.pluralPtBr]
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: " · ")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            HStack(alignment: .top, spacing: DS.Spacing.sm) {
                VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                    Text(item.namePtBr)
                        .font(DS.TypeFont.lead)
                        .tracking(-0.28)
                        .foregroundStyle(DS.Palette.ink)
                        .textSelection(.enabled)

                    if !metaLine.isEmpty {
                        Text(metaLine)
                            .font(DS.TypeFont.caption)
                            .tracking(-0.224)
                            .foregroundStyle(DS.Palette.inkMuted48)
                    }
                }

                Spacer()

                saveButton
            }

            Text(item.meaningZh)
                .font(DS.TypeFont.tagline)
                .tracking(-0.224)
                .foregroundStyle(DS.Palette.ink)

            PtBrAudioButtons(
                text: item.namePtBr,
                keyPrefix: "obj_\(item.id.uuidString)"
            )

            if !item.pronunciationTipZh.isEmpty || !item.usageNoteZh.isEmpty {
                VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                    if !item.pronunciationTipZh.isEmpty {
                        Text(item.pronunciationTipZh)
                            .font(DS.TypeFont.caption)
                            .tracking(-0.224)
                            .lineSpacing(4)
                            .foregroundStyle(DS.Palette.inkMuted48)
                    }
                    if !item.usageNoteZh.isEmpty {
                        Text(item.usageNoteZh)
                            .font(DS.TypeFont.caption)
                            .tracking(-0.224)
                            .lineSpacing(4)
                            .foregroundStyle(DS.Palette.inkMuted48)
                    }
                }
            }

            if !item.examplePtBr.isEmpty {
                Rectangle()
                    .fill(DS.Palette.dividerSoft)
                    .frame(height: 1)
                    .padding(.vertical, DS.Spacing.xxs)

                VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                    Text(item.examplePtBr)
                        .font(DS.TypeFont.body)
                        .tracking(-0.374)
                        .lineSpacing(6)
                        .foregroundStyle(DS.Palette.ink)
                        .textSelection(.enabled)

                    if !item.exampleZh.isEmpty {
                        Text(item.exampleZh)
                            .font(DS.TypeFont.caption)
                            .tracking(-0.224)
                            .foregroundStyle(DS.Palette.inkMuted48)
                    }

                    PtBrAudioButtons(
                        text: item.examplePtBr,
                        keyPrefix: "obj_ex_\(item.id.uuidString)",
                        compact: true
                    )
                }
            }
        }
        .appleUtilityCard(padding: DS.Spacing.lg)
    }

    private var saveButton: some View {
        Button(action: onSave) {
            Text(isSaved ? "已存" : "收藏")
                .font(DS.TypeFont.caption)
                .tracking(-0.224)
                .foregroundStyle(isSaved ? DS.Palette.inkMuted48 : DS.Palette.primary)
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(isSaved ? DS.Palette.pearl : DS.Palette.canvas)
                .clipShape(Capsule())
                .overlay(
                    Capsule()
                        .stroke(isSaved ? DS.Palette.hairline : DS.Palette.primary, lineWidth: 1)
                )
        }
        .buttonStyle(AppleScaleButtonStyle())
        .disabled(isSaved)
    }
}
