import SwiftUI

/// 识字精解卡片：支持整句翻译发音，以及点击逐词翻译解释与单字发音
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
        VStack(alignment: .leading, spacing: 14) {
            // 原句与收藏按钮
            HStack(alignment: .top, spacing: 10) {
                Text(segment.sentencePtBr)
                    .font(.title3.bold())
                    .textSelection(.enabled)
                Spacer()
                Button(action: onSaveSentence) {
                    Label(isSentenceSaved ? "已收整句" : "收整句", systemImage: isSentenceSaved ? "bookmark.fill" : "bookmark")
                        .font(.caption.weight(.semibold))
                }
                .buttonStyle(.borderedProminent)
                .tint(isSentenceSaved ? .gray : .accentColor)
                .controlSize(.small)
                .disabled(isSentenceSaved)
            }

            // 整句双速发音
            PtBrAudioButtons(
                text: segment.sentencePtBr,
                keyPrefix: "seg_\(segment.id.uuidString)"
            )

            // 中文整句翻译与句意简析
            VStack(alignment: .leading, spacing: 4) {
                Text("整句翻译：\(segment.translationZh)")
                    .font(.body.weight(.semibold))
                if !segment.grammarSummaryZh.isEmpty {
                    Text(segment.grammarSummaryZh)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.tertiarySystemBackground))
            .clipShape(RoundedRectangle(cornerRadius: 12))

            // 逐词点击拆解区
            if !segment.words.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("点击下方单词查看逐词翻译、发音与解释")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button(showAllWordsList ? "收起列表" : "全部词表") {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                showAllWordsList.toggle()
                            }
                        }
                        .font(.caption.weight(.semibold))
                    }

                    FlowLayout(spacing: 8) {
                        ForEach(segment.words) { word in
                            let isSelected = selectedWord?.id == word.id
                            Button {
                                selectedWordID = word.id
                            } label: {
                                VStack(spacing: 2) {
                                    Text(word.surface)
                                        .font(.subheadline.weight(.semibold))
                                    Text(word.meaningZh)
                                        .font(.caption2)
                                        .opacity(0.85)
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(isSelected ? Color.accentColor : Color(.tertiarySystemBackground))
                                .foregroundStyle(isSelected ? Color.white : Color.primary)
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    if let focused = selectedWord {
                        wordDetailBox(focused)
                    }

                    if showAllWordsList {
                        Divider()
                        VStack(spacing: 10) {
                            ForEach(segment.words) { word in
                                wordDetailBox(word)
                            }
                        }
                    }
                }
            }
        }
        .padding(16)
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .onAppear {
            if selectedWordID == nil {
                selectedWordID = segment.words.first?.id
            }
        }
    }

    private func wordDetailBox(_ word: WordBreakdownItem) -> some View {
        let saved = isWordSaved(word)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 8) {
                        Text(word.surface)
                            .font(.headline)
                        if !word.lemma.isEmpty && word.lemma.lowercased() != word.surface.lowercased() {
                            Text("原形: \(word.lemma)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    if !word.partOfSpeech.isEmpty {
                        Text(word.partOfSpeech)
                            .font(.caption2.weight(.semibold))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(Color.accentColor.opacity(0.15))
                            .foregroundStyle(Color.accentColor)
                            .clipShape(Capsule())
                    }
                }
                Spacer()
                Button {
                    onSaveWord(word)
                } label: {
                    Label(saved ? "已收藏" : "存单词", systemImage: saved ? "bookmark.fill" : "plus.circle")
                        .font(.caption.weight(.semibold))
                }
                .buttonStyle(.bordered)
                .tint(saved ? .gray : .accentColor)
                .controlSize(.small)
                .disabled(saved)
            }

            Text("释义：\(word.meaningZh)")
                .font(.subheadline.weight(.semibold))

            if !word.explanationZh.isEmpty {
                Text(word.explanationZh)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            PtBrAudioButtons(
                text: word.surface,
                keyPrefix: "word_\(word.id.uuidString)",
                compact: true
            )
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}
