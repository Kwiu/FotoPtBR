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
            return "单词"
        case .sentence:
            return "句子"
        }
    }
}

/// 笔记本列表页（DESIGN.md：纯白顶栏 + 胶囊搜索框 + #F5F5F7 卡片画廊）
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
                headerBand

                if filteredNotes.isEmpty {
                    emptyView
                } else {
                    ScrollView {
                        LazyVStack(spacing: DS.Spacing.sm) {
                            ForEach(filteredNotes) { note in
                                NavigationLink {
                                    NoteDetailView(note: note)
                                } label: {
                                    noteRow(note)
                                }
                                .buttonStyle(.plain)
                                .contextMenu {
                                    Button(role: .destructive) {
                                        deleteNote(note)
                                    } label: {
                                        Label("删除", systemImage: "trash")
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, DS.Spacing.lg)
                        .padding(.vertical, DS.Spacing.lg)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(DS.Palette.parchment.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    private var headerBand: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            HStack(alignment: .firstTextBaseline) {
                Text("笔记")
                    .font(DS.TypeFont.displayMd)
                    .tracking(-0.374)
                    .foregroundStyle(DS.Palette.ink)

                Spacer()

                if !notes.isEmpty {
                    Text("\(notes.count)")
                        .font(DS.TypeFont.caption)
                        .tracking(-0.224)
                        .foregroundStyle(DS.Palette.inkMuted48)
                }
            }

            // DESIGN.md search-input pill
            HStack(spacing: DS.Spacing.xs) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 14, weight: .regular))
                    .foregroundStyle(DS.Palette.inkMuted48)

                TextField("搜索", text: $searchText)
                    .font(DS.TypeFont.body)
                    .tracking(-0.374)
                    .foregroundStyle(DS.Palette.ink)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()

                if !searchText.isEmpty {
                    Button {
                        searchText = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 15))
                            .foregroundStyle(DS.Palette.inkMuted48)
                    }
                }
            }
            .padding(.horizontal, 18)
            .frame(height: 44)
            .background(DS.Palette.canvas)
            .clipShape(Capsule())
            .overlay(
                Capsule()
                    .stroke(Color.black.opacity(0.08), lineWidth: 1)
            )

            HStack(spacing: DS.Spacing.xs) {
                ForEach(NotebookFilter.allCases) { tab in
                    AppleOptionChip(
                        title: tab.titleZh,
                        isSelected: filter == tab
                    ) {
                        filter = tab
                    }
                }
                Spacer()
            }
        }
        .padding(.horizontal, DS.Spacing.lg)
        .padding(.top, DS.Spacing.md)
        .padding(.bottom, DS.Spacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(DS.Palette.canvas)
    }

    private func noteRow(_ note: NoteItem) -> some View {
        HStack(spacing: DS.Spacing.sm) {
            if let thumbnail = ImageStorageService.loadThumbnail(named: note.imageFileName) {
                Image(uiImage: thumbnail)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 48, height: 48)
                    .clipShape(RoundedRectangle(cornerRadius: DS.Radius.sm))
            }

            VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                HStack(spacing: 6) {
                    Text(note.ptBrText)
                        .font(DS.TypeFont.bodyStrong)
                        .tracking(-0.374)
                        .foregroundStyle(DS.Palette.ink)
                        .lineLimit(2)

                    if note.isMastered {
                        Circle()
                            .fill(DS.Palette.primary)
                            .frame(width: 6, height: 6)
                    }
                }

                Text(note.meaningZh)
                    .font(DS.TypeFont.caption)
                    .tracking(-0.224)
                    .foregroundStyle(DS.Palette.inkMuted48)
                    .lineLimit(2)
            }

            Spacer()

            let audioKey = "list_\(note.id.uuidString)"
            let isPlaying = speechService.speakingUtteranceKey == audioKey
            AppleCircularIconButton(
                systemImage: isPlaying ? "stop.fill" : "speaker.wave.2",
                foreground: isPlaying ? DS.Palette.canvas : DS.Palette.primary,
                background: isPlaying ? DS.Palette.primary : DS.Palette.pearl
            ) {
                speechService.speak(note.ptBrText, slow: false, key: audioKey)
            }
        }
        .appleUtilityCard(padding: DS.Spacing.md)
    }

    private var emptyView: some View {
        VStack(spacing: DS.Spacing.lg) {
            Spacer()
            Text("暂无笔记")
                .font(DS.TypeFont.tagline)
                .tracking(0.231)
                .foregroundStyle(DS.Palette.ink)

            if notes.isEmpty {
                ApplePrimaryPillButton(title: "导入示例") {
                    importStarterCards()
                }
            }
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }

    private func deleteNote(_ note: NoteItem) {
        let fileName = note.imageFileName
        let targetID = note.id
        modelContext.delete(note)
        try? modelContext.save()

        if let fileName,
           !notes.contains(where: { $0.id != targetID && $0.imageFileName == fileName }) {
            ImageStorageService.deleteThumbnail(named: fileName)
        }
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
