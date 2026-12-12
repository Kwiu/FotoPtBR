import SwiftData
import SwiftUI

enum NotebookFilter: String, CaseIterable, Identifiable {
    case all
    case word
    case sentence

    var id: String { rawValue }

    var titleZh: String {
        switch self {
        case .all:
            return "全部"
        case .word:
            return "单词·物品"
        case .sentence:
            return "句子"
        }
    }
}

/// 笔记本列表页：支持按词/句筛选、中葡双语检索、快捷发音与点击查看详情
struct NotebookListView: View {
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var speechService: SpeechService
    @Query(sort: \NoteItem.createdAt, order: .reverse) private var notes: [NoteItem]

    @State private var filter: NotebookFilter = .all
    @State private var searchText: String = ""

    private var filteredNotes: [NoteItem] {
        notes.filter { item in
            let matchesFilter: Bool
            switch filter {
            case .all:
                matchesFilter = true
            case .word:
                matchesFilter = item.kind == .word
            case .sentence:
                matchesFilter = item.kind == .sentence
            }

            let trimmedSearch = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            guard !trimmedSearch.isEmpty else {
                return matchesFilter
            }

            let matchesText = item.ptBrText.lowercased().contains(trimmedSearch)
                || item.lemma.lowercased().contains(trimmedSearch)
                || item.meaningZh.lowercased().contains(trimmedSearch)
                || item.userMemo.lowercased().contains(trimmedSearch)

            return matchesFilter && matchesText
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("笔记分类", selection: $filter) {
                    ForEach(NotebookFilter.allCases) { tab in
                        Text(tab.titleZh).tag(tab)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                .padding(.vertical, 8)

                if filteredNotes.isEmpty {
                    emptyView
                } else {
                    List {
                        ForEach(filteredNotes) { note in
                            NavigationLink {
                                NoteDetailView(note: note)
                            } label: {
                                noteRow(note)
                            }
                        }
                        .onDelete(perform: deleteNotes)
                    }
                    .listStyle(.insetGrouped)
                }
            }
            .navigationTitle("巴葡笔记本 (\(notes.count))")
            .searchable(text: $searchText, prompt: "搜索巴西葡语词句、原形或中文释义")
        }
    }

    private func noteRow(_ note: NoteItem) -> some View {
        HStack(spacing: 12) {
            if let thumbnail = ImageStorageService.loadThumbnail(named: note.imageFileName) {
                Image(uiImage: thumbnail)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 52, height: 52)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
            } else {
                RoundedRectangle(cornerRadius: 10)
                    .fill(Color.accentColor.opacity(0.12))
                    .frame(width: 52, height: 52)
                    .overlay {
                        Image(systemName: note.kind == .word ? "textformat.abc" : "text.quote")
                            .foregroundStyle(Color.accentColor)
                    }
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(note.ptBrText)
                        .font(.headline)
                        .lineLimit(2)
                    if note.isMastered {
                        Image(systemName: "checkmark.seal.fill")
                            .font(.caption)
                            .foregroundStyle(.green)
                    }
                }

                Text(note.meaningZh)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)

                HStack(spacing: 6) {
                    Text(note.kind.badgeText)
                        .font(.caption2.weight(.semibold))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.accentColor.opacity(0.14))
                        .foregroundStyle(Color.accentColor)
                        .clipShape(Capsule())

                    if !note.partOfSpeechOrGender.isEmpty {
                        Text(note.partOfSpeechOrGender)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Spacer()

            Button {
                speechService.speak(note.ptBrText, slow: false, key: "list_\(note.id.uuidString)")
            } label: {
                Image(systemName: speechService.speakingUtteranceKey == "list_\(note.id.uuidString)" ? "stop.circle.fill" : "speaker.wave.2.circle.fill")
                    .font(.title2)
                    .foregroundStyle(Color.accentColor)
            }
            .buttonStyle(.plain)
        }
        .padding(.vertical, 4)
    }

    private var emptyView: some View {
        VStack(spacing: 12) {
            Spacer()
            Image(systemName: "book.closed")
                .font(.system(size: 46))
                .foregroundStyle(.secondary)
            if notes.isEmpty {
                Text("笔记本还是空的")
                    .font(.headline)
                Text("在「拍学识图」识别物体或文字后点击收藏，或者导入精选入门词库。")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)

                Button {
                    importStarterCards()
                } label: {
                    Label("导入 6 条巴葡入门词句", systemImage: "sparkles")
                }
                .buttonStyle(.borderedProminent)
            } else {
                Text("没有找到匹配的笔记")
                    .font(.headline)
                Text("请尝试更换筛选分类或搜索关键词。")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
    }

    private func deleteNotes(at offsets: IndexSet) {
        let targets = offsets.map { filteredNotes[$0] }
        for note in targets {
            let fileName = note.imageFileName
            modelContext.delete(note)
            if let fileName,
               !notes.contains(where: { $0.id != note.id && $0.imageFileName == fileName }) {
                ImageStorageService.deleteThumbnail(named: fileName)
            }
        }
        try? modelContext.save()
    }

    private func importStarterCards() {
        let existingKeys = Set(notes.map { $0.ptBrText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() })
        for seed in NoteItem.starterSeeds {
            let key = seed.ptBrText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if !existingKeys.contains(key) {
                modelContext.insert(seed.toNoteItem())
            }
        }
        try? modelContext.save()
    }
}
