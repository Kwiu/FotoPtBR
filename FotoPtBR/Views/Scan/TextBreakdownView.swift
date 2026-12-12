import SwiftUI

/// 识字整句翻译与可点击逐词精解（DESIGN.md Utility Card）
struct TextBreakdownView: View {
    let segment: RecognizedTextSegment
    let isSentenceSaved: Bool
    let isWordSaved: (WordBreakdownItem) -> Bool
    let onSaveSentence: () -> Void
    let onSaveWord: (WordBreakdownItem) -> Void

    @State private var selectedWordID: UUID?
    @State private var showAllWordsList: Bool = false

    private var selectedWord: WordBreakdownItem? {
        if let selectedWordID,
           let matched = segment.words.first(where: { $0.id == selectedWordID }) {
            return matched
        }
        return segment.words.first
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            HStack(alignment: .top, spacing: DS.Spacing.sm) {
                Text(segment.sentencePtBr)
                    .font(DS.TypeFont.tagline)
                    .tracking(-0.224)
                    .foregroundStyle(DS.Palette.ink)
                    .textSelection(.enabled)

                Spacer()

                Button(action: onSaveSentence) {
                    Text(isSentenceSaved ? "已存" : "收藏")
                        .font(DS.TypeFont.caption)
                        .tracking(-0.224)
                        .foregroundStyle(isSentenceSaved ? DS.Palette.inkMuted48 : DS.Palette.primary)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background(isSentenceSaved ? DS.Palette.pearl : DS.Palette.canvas)
                        .clipShape(Capsule())
                        .overlay(
                            Capsule()
                                .stroke(isSentenceSaved ? DS.Palette.hairline : DS.Palette.primary, lineWidth: 1)
                        )
                }
                .buttonStyle(AppleScaleButtonStyle())
                .disabled(isSentenceSaved)
            }

            PtBrAudioButtons(
                text: segment.sentencePtBr,
                keyPrefix: "seg_\(segment.id.uuidString)"
            )

            VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                Text(segment.translationZh)
                    .font(DS.TypeFont.body)
                    .tracking(-0.374)
                    .lineSpacing(6)
                    .foregroundStyle(DS.Palette.ink)

                if !segment.grammarSummaryZh.isEmpty {
                    Text(segment.grammarSummaryZh)
                        .font(DS.TypeFont.caption)
                        .tracking(-0.224)
                        .lineSpacing(4)
                        .foregroundStyle(DS.Palette.inkMuted48)
                }
            }

            if !segment.words.isEmpty {
                Rectangle()
                    .fill(DS.Palette.dividerSoft)
                    .frame(height: 1)

                FlowLayout(spacing: DS.Spacing.xs) {
                    ForEach(segment.words) { word in
                        let isSelected = selectedWord?.id == word.id
                        Button {
                            selectedWordID = word.id
                        } label: {
                            VStack(spacing: 2) {
                                Text(word.surface)
                                    .font(DS.TypeFont.captionStrong)
                                    .tracking(-0.224)
                                Text(word.meaningZh)
                                    .font(DS.TypeFont.finePrint)
                                    .tracking(-0.12)
                                    .foregroundStyle(DS.Palette.inkMuted48)
                            }
                            .foregroundStyle(DS.Palette.ink)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(DS.Palette.pearl)
                            .clipShape(RoundedRectangle(cornerRadius: DS.Radius.md))
                            .overlay(
                                RoundedRectangle(cornerRadius: DS.Radius.md)
                                    .stroke(
                                        isSelected ? DS.Palette.primaryFocus : DS.Palette.hairline,
                                        lineWidth: isSelected ? 2 : 1
                                    )
                            )
                        }
                        .buttonStyle(AppleScaleButtonStyle())
                    }
                }

                if let focused = selectedWord {
                    wordDetailBox(focused)
                }

                HStack {
                    Spacer()
                    Button(showAllWordsList ? "收起全部" : "展开全部词表") {
                        withAnimation(.easeOut(duration: 0.18)) {
                            showAllWordsList.toggle()
                        }
                    }
                    .font(DS.TypeFont.caption)
                    .tracking(-0.224)
                    .foregroundStyle(DS.Palette.primary)
                }

                if showAllWordsList {
                    VStack(spacing: DS.Spacing.sm) {
                        ForEach(segment.words) { word in
                            wordDetailBox(word)
                        }
                    }
                }
            }
        }
        .appleUtilityCard(padding: DS.Spacing.lg)
        .onAppear {
            if selectedWordID == nil {
                selectedWordID = segment.words.first?.id
            }
        }
    }

    private func wordDetailBox(_ word: WordBreakdownItem) -> some View {
        let saved = isWordSaved(word)
        let meta = [
            word.partOfSpeech,
            (!word.lemma.isEmpty && word.lemma.lowercased() != word.surface.lowercased()) ? word.lemma : ""
        ]
            .filter { !$0.isEmpty }
            .joined(separator: " · ")

        return VStack(alignment: .leading, spacing: DS.Spacing.xs) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(word.surface)
                        .font(DS.TypeFont.bodyStrong)
                        .tracking(-0.374)
                        .foregroundStyle(DS.Palette.ink)

                    if !meta.isEmpty {
                        Text(meta)
                            .font(DS.TypeFont.finePrint)
                            .tracking(-0.12)
                            .foregroundStyle(DS.Palette.inkMuted48)
                    }
                }

                Spacer()

                Button {
                    onSaveWord(word)
                } label: {
                    Text(saved ? "已存" : "+ 收藏")
                        .font(DS.TypeFont.caption)
                        .tracking(-0.224)
                        .foregroundStyle(saved ? DS.Palette.inkMuted48 : DS.Palette.primary)
                }
                .buttonStyle(AppleScaleButtonStyle())
                .disabled(saved)
            }

            Text(word.meaningZh)
                .font(DS.TypeFont.body)
                .tracking(-0.374)
                .foregroundStyle(DS.Palette.ink)

            if !word.explanationZh.isEmpty {
                Text(word.explanationZh)
                    .font(DS.TypeFont.caption)
                    .tracking(-0.224)
                    .lineSpacing(4)
                    .foregroundStyle(DS.Palette.inkMuted48)
            }

            PtBrAudioButtons(
                text: word.surface,
                keyPrefix: "word_\(word.id.uuidString)",
                compact: true
            )
            .padding(.top, 2)
        }
        .padding(DS.Spacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(DS.Palette.parchment)
        .clipShape(RoundedRectangle(cornerRadius: DS.Radius.md))
    }
}
