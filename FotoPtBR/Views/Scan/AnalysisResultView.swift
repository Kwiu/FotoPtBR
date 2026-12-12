import SwiftData
import SwiftUI
import UIKit

enum ResultTab: String, CaseIterable, Identifiable {
    case objects
    case text

    var id: String { rawValue }
}

/// 同图双识结果总览页（识物学词 + 识字精解）
struct AnalysisResultView: View {
    let result: PhotoAnalysisResult
    let sourceImage: UIImage?

    @Environment(\.modelContext) private var modelContext
    @Query private var savedNotes: [NoteItem]

    @State private var activeTab: ResultTab = .objects
    @State private var cachedImageFileName: String?
    @State private var toastMessage: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if !result.sceneSummaryZh.isEmpty {
                HStack(spacing: 8) {
                    Image(systemName: "photo.badge.checkmark")
                        .foregroundStyle(Color.accentColor)
                    Text(result.sceneSummaryZh)
                        .font(.subheadline.weight(.medium))
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.accentColor.opacity(0.10))
                .clipShape(RoundedRectangle(cornerRadius: 12))
            }

            if let toastMessage {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                    Text(toastMessage)
                        .font(.caption.weight(.medium))
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Color.green.opacity(0.12))
                .clipShape(Capsule())
            }

            Picker("结果分类", selection: $activeTab) {
                Text("识物学词 (\(result.objects.count))").tag(ResultTab.objects)
                Text("识字精解 (\(result.textSegments.count))").tag(ResultTab.text)
            }
            .pickerStyle(.segmented)

            if activeTab == .objects {
                if result.objects.isEmpty {
                    emptySectionCard("未在当前模式中识别出明显物体", hint: "可尝试切换为「智能全识」或「仅识物体」模式，或切换到「识字精解」查看文字解析。")
                } else {
                    ForEach(result.objects) { item in
                        ObjectCardView(
                            item: item,
                            isSaved: isAlreadySaved(item.namePtBr),
                            onSave: { saveObjectItem(item) }
                        )
                    }
                }
            } else {
                if result.textSegments.isEmpty {
                    emptySectionCard("未检测到清晰的文字内容", hint: "若照片中主要是物品，可切换到「识物学词」标签查看该物品的巴西葡语名称。")
                } else {
                    ForEach(result.textSegments) { segment in
                        TextBreakdownView(
                            segment: segment,
                            isSentenceSaved: isAlreadySaved(segment.sentencePtBr),
                            isWordSaved: { word in isAlreadySaved(word.surface) },
                            onSaveSentence: { saveSentenceSegment(segment) },
                            onSaveWord: { word in saveWordItem(word, in: segment) }
                        )
                    }
                }
            }
        }
        .onAppear {
            selectInitialTab()
        }
        .onChange(of: result) { _, _ in
            cachedImageFileName = nil
            selectInitialTab()
        }
    }

    private func selectInitialTab() {
        if result.objects.isEmpty && !result.textSegments.isEmpty {
            activeTab = .text
        } else {
            activeTab = .objects
        }
    }

    private func emptySectionCard(_ title: String, hint: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.headline)
            Text(hint)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private func normalizedKey(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    private func isAlreadySaved(_ ptBrText: String) -> Bool {
        let key = normalizedKey(ptBrText)
        guard !key.isEmpty else { return false }
        return savedNotes.contains { normalizedKey($0.ptBrText) == key }
    }

    private func ensureSavedImageFileName() -> String? {
        if let cachedImageFileName {
            return cachedImageFileName
        }
        guard let sourceImage else { return nil }
        let fileName = ImageStorageService.saveThumbnail(sourceImage)
        cachedImageFileName = fileName
        return fileName
    }

    private func saveObjectItem(_ item: RecognizedObjectItem) {
        guard !isAlreadySaved(item.namePtBr) else {
            showToast("「\(item.namePtBr)」已在笔记本中")
            return
        }
        let explanationParts = [item.pronunciationTipZh, item.usageNoteZh]
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        let note = NoteItem(
            kind: .word,
            ptBrText: item.namePtBr,
            lemma: item.lemma,
            partOfSpeechOrGender: item.gender.isEmpty ? "名词" : item.gender,
            meaningZh: item.meaningZh,
            explanationZh: explanationParts.joined(separator: "\n"),
            examplePtBr: item.examplePtBr,
            exampleZh: item.exampleZh,
            imageFileName: ensureSavedImageFileName()
        )
        modelContext.insert(note)
        try? modelContext.save()
        showToast("已将「\(item.namePtBr)」加入笔记本与单词卡片")
    }

    private func saveSentenceSegment(_ segment: RecognizedTextSegment) {
        guard !isAlreadySaved(segment.sentencePtBr) else {
            showToast("该句已在笔记本中")
            return
        }
        let wordSummary = segment.words
            .map { "\($0.surface)(\($0.meaningZh))" }
            .joined(separator: " · ")

        let explanation = [
            segment.grammarSummaryZh,
            wordSummary.isEmpty ? "" : "逐词参考：\(wordSummary)"
        ]
            .filter { !$0.isEmpty }
            .joined(separator: "\n\n")

        let note = NoteItem(
            kind: .sentence,
            ptBrText: segment.sentencePtBr,
            lemma: "",
            partOfSpeechOrGender: "识别整句",
            meaningZh: segment.translationZh,
            explanationZh: explanation,
            examplePtBr: segment.sentencePtBr,
            exampleZh: segment.translationZh,
            imageFileName: ensureSavedImageFileName()
        )
        modelContext.insert(note)
        try? modelContext.save()
        showToast("已将整句加入笔记本与单词卡片")
    }

    private func saveWordItem(_ word: WordBreakdownItem, in segment: RecognizedTextSegment) {
        guard !isAlreadySaved(word.surface) else {
            showToast("「\(word.surface)」已在笔记本中")
            return
        }
        let note = NoteItem(
            kind: .word,
            ptBrText: word.surface,
            lemma: word.lemma,
            partOfSpeechOrGender: word.partOfSpeech.isEmpty ? "词汇" : word.partOfSpeech,
            meaningZh: word.meaningZh,
            explanationZh: word.explanationZh,
            examplePtBr: segment.sentencePtBr,
            exampleZh: segment.translationZh,
            imageFileName: ensureSavedImageFileName()
        )
        modelContext.insert(note)
        try? modelContext.save()
        showToast("已将「\(word.surface)」加入笔记本与单词卡片")
    }

    private func showToast(_ message: String) {
        toastMessage = message
        Task {
            try? await Task.sleep(nanoseconds: 2_400_000_000)
            if toastMessage == message {
                toastMessage = nil
            }
        }
    }
}
