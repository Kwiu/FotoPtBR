import SwiftData
import SwiftUI
import UIKit

enum ResultTab: String, CaseIterable, Identifiable {
    case objects
    case text

    var id: String { rawValue }
}

/// 同图双识结果（极简 Apple Gallery 卡片呈现）
struct AnalysisResultView: View {
    let result: PhotoAnalysisResult
    let sourceImage: UIImage?

    @Environment(\.modelContext) private var modelContext
    @Query private var savedNotes: [NoteItem]

    @State private var activeTab: ResultTab = .objects
    @State private var cachedImageFileName: String?
    @State private var toastMessage: String?

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            if !result.sceneSummaryZh.isEmpty {
                Text(result.sceneSummaryZh)
                    .font(DS.TypeFont.caption)
                    .tracking(-0.224)
                    .foregroundStyle(DS.Palette.inkMuted48)
            }

            if let toastMessage {
                Text(toastMessage)
                    .font(DS.TypeFont.caption)
                    .tracking(-0.224)
                    .foregroundStyle(DS.Palette.canvas)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(DS.Palette.tileDark)
                    .clipShape(Capsule())
            }

            HStack(spacing: DS.Spacing.xs) {
                AppleOptionChip(
                    title: "识物 (\(result.objects.count))",
                    isSelected: activeTab == .objects
                ) {
                    activeTab = .objects
                }
                AppleOptionChip(
                    title: "识字 (\(result.textSegments.count))",
                    isSelected: activeTab == .text
                ) {
                    activeTab = .text
                }
                Spacer()
            }

            if activeTab == .objects {
                if result.objects.isEmpty {
                    emptySectionCard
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
                    emptySectionCard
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

    private var emptySectionCard: some View {
        Text("暂无内容")
            .font(DS.TypeFont.caption)
            .tracking(-0.224)
            .foregroundStyle(DS.Palette.inkMuted48)
            .appleUtilityCard(padding: DS.Spacing.lg)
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
        guard !isAlreadySaved(item.namePtBr) else { return }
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
        showToast("已收藏")
    }

    private func saveSentenceSegment(_ segment: RecognizedTextSegment) {
        guard !isAlreadySaved(segment.sentencePtBr) else { return }
        let wordSummary = segment.words
            .map { "\($0.surface) · \($0.meaningZh)" }
            .joined(separator: "  ")

        let explanation = [segment.grammarSummaryZh, wordSummary]
            .filter { !$0.isEmpty }
            .joined(separator: "\n\n")

        let note = NoteItem(
            kind: .sentence,
            ptBrText: segment.sentencePtBr,
            lemma: "",
            partOfSpeechOrGender: "整句",
            meaningZh: segment.translationZh,
            explanationZh: explanation,
            examplePtBr: segment.sentencePtBr,
            exampleZh: segment.translationZh,
            imageFileName: ensureSavedImageFileName()
        )
        modelContext.insert(note)
        try? modelContext.save()
        showToast("已收藏")
    }

    private func saveWordItem(_ word: WordBreakdownItem, in segment: RecognizedTextSegment) {
        guard !isAlreadySaved(word.surface) else { return }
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
        showToast("已收藏")
    }

    private func showToast(_ message: String) {
        toastMessage = message
        Task {
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            if toastMessage == message {
                toastMessage = nil
            }
        }
    }
}
