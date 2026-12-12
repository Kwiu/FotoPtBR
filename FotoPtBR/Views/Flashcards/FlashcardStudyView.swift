import SwiftData
import SwiftUI

enum FlashcardFilter: String, CaseIterable, Identifiable {
    case all
    case words
    case sentences
    case unmastered

    var id: String { rawValue }

    var titleZh: String {
        switch self {
        case .all:
            return "全部"
        case .words:
            return "单词"
        case .sentences:
            return "句子"
        case .unmastered:
            return "待掌握"
        }
    }
}

/// 单词卡片背诵页：正面展示巴葡单词/句子与发音，点一下卡片即可翻转查看中文意思、翻译与语法解析
struct FlashcardStudyView: View {
    let onGoScan: () -> Void

    @Environment(\.modelContext) private var modelContext
    @Query(sort: \NoteItem.createdAt, order: .reverse) private var notes: [NoteItem]

    @State private var filter: FlashcardFilter = .all
    @State private var orderedIDs: [UUID] = []
    @State private var currentIndex: Int = 0
    @State private var isRevealed: Bool = false

    private var filteredNotes: [NoteItem] {
        let base: [NoteItem]
        switch filter {
        case .all:
            base = notes
        case .words:
            base = notes.filter { $0.kind == .word }
        case .sentences:
            base = notes.filter { $0.kind == .sentence }
        case .unmastered:
            base = notes.filter { !$0.isMastered }
        }

        guard !orderedIDs.isEmpty else { return base }
        let orderMap = Dictionary(uniqueKeysWithValues: orderedIDs.enumerated().map { ($1, $0) })
        return base.sorted { lhs, rhs in
            let l = orderMap[lhs.id] ?? Int.max
            let r = orderMap[rhs.id] ?? Int.max
            if l != r { return l < r }
            return lhs.createdAt > rhs.createdAt
        }
    }

    private var currentNote: NoteItem? {
        let deck = filteredNotes
        guard !deck.isEmpty else { return nil }
        let safeIndex = min(max(0, currentIndex), deck.count - 1)
        return deck[safeIndex]
    }

    private var masteredCount: Int {
        notes.filter { $0.isMastered }.count
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 14) {
                Picker("卡片范围", selection: $filter) {
                    ForEach(FlashcardFilter.allCases) { item in
                        Text(item.titleZh).tag(item)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)

                if let card = currentNote {
                    progressHeader(total: filteredNotes.count)
                        .padding(.horizontal)

                    ScrollView {
                        flashcardBody(card)
                            .padding(.horizontal)
                            .padding(.vertical, 4)
                    }

                    studyControls(for: card, total: filteredNotes.count)
                        .padding(.horizontal)
                        .padding(.bottom, 8)
                } else {
                    emptyDeckState
                        .padding()
                }
            }
            .navigationTitle("单词卡片背诵")
            .toolbar {
                if filteredNotes.count > 1 {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            shuffleDeck()
                        } label: {
                            Label("随机", systemImage: "shuffle")
                        }
                    }
                }
            }
            .onChange(of: filter) { _, _ in
                currentIndex = 0
                isRevealed = false
            }
            .onChange(of: notes.count) { _, _ in
                syncOrder()
            }
            .onAppear {
                syncOrder()
            }
        }
    }

    private func progressHeader(total: Int) -> some View {
        let safeCurrent = min(currentIndex + 1, max(1, total))
        return VStack(spacing: 6) {
            HStack {
                Text("第 \(safeCurrent) / \(total) 张")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Text("总已掌握 \(masteredCount) / \(notes.count)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            ProgressView(value: Double(safeCurrent), total: Double(max(1, total)))
                .tint(Color.accentColor)
        }
    }

    private func flashcardBody(_ card: NoteItem) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            // 顶部状态栏
            HStack {
                Text(card.kind.titleZh)
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Color.accentColor.opacity(0.15))
                    .foregroundStyle(Color.accentColor)
                    .clipShape(Capsule())

                if !card.partOfSpeechOrGender.isEmpty {
                    Text(card.partOfSpeechOrGender)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Label(
                    card.isMastered ? "已掌握" : "复习中",
                    systemImage: card.isMastered ? "checkmark.seal.fill" : "clock.arrow.circlepath"
                )
                .font(.caption.weight(.semibold))
                .foregroundStyle(card.isMastered ? .green : .orange)
            }

            if let uiImage = ImageStorageService.loadThumbnail(named: card.imageFileName) {
                HStack {
                    Spacer()
                    Image(uiImage: uiImage)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 110, height: 80)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                    Spacer()
                }
            }

            // 正面核心巴葡单词或句子
            VStack(spacing: 10) {
                Text(card.ptBrText)
                    .font(card.kind == .word ? .largeTitle.bold() : .title2.bold())
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)

                if !card.lemma.isEmpty && isRevealed {
                    Text("词典原形：\(card.lemma)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                PtBrAudioButtons(
                    text: card.ptBrText,
                    keyPrefix: "card_front_\(card.id.uuidString)"
                )
            }
            .padding(.vertical, 6)

            if isRevealed {
                Divider()

                // 背面：中文意思 / 翻译 / 解析 / 例句
                VStack(alignment: .leading, spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(card.kind == .word ? "中文意思" : "整句中文翻译")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        Text(card.meaningZh)
                            .font(.title3.bold())
                            .foregroundStyle(.primary)
                    }

                    if !card.explanationZh.isEmpty {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("语法与发音解析")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                            Text(card.explanationZh)
                                .font(.subheadline)
                                .foregroundStyle(.primary)
                        }
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color(.tertiarySystemBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    }

                    if !card.examplePtBr.isEmpty && card.examplePtBr != card.ptBrText {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("地道例句")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                            Text(card.examplePtBr)
                                .font(.body.weight(.medium))
                            if !card.exampleZh.isEmpty {
                                Text(card.exampleZh)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                            PtBrAudioButtons(
                                text: card.examplePtBr,
                                keyPrefix: "card_ex_\(card.id.uuidString)",
                                compact: true
                            )
                        }
                    }

                    if !card.userMemo.isEmpty {
                        Label("个人备注：\(card.userMemo)", systemImage: "note.text")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .transition(.opacity.combined(with: .move(edge: .bottom)))
            } else {
                HStack {
                    Spacer()
                    Label("点一下卡片查看意思、翻译与解析", systemImage: "hand.tap.fill")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Color.accentColor)
                    Spacer()
                }
                .padding(.vertical, 26)
                .background(Color.accentColor.opacity(0.08))
                .clipShape(RoundedRectangle(cornerRadius: 12))
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, minHeight: 310, alignment: .topLeading)
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .overlay(
            RoundedRectangle(cornerRadius: 20)
                .stroke(isRevealed ? Color.accentColor.opacity(0.4) : Color.clear, lineWidth: 1.5)
        )
        .contentShape(Rectangle())
        .onTapGesture {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                isRevealed.toggle()
            }
        }
    }

    private func studyControls(for card: NoteItem, total: Int) -> some View {
        HStack(spacing: 10) {
            Button {
                moveIndex(delta: -1, total: total)
            } label: {
                Image(systemName: "chevron.left")
                    .frame(width: 36, height: 36)
            }
            .buttonStyle(.bordered)
            .disabled(total <= 1)

            Button {
                card.markReviewed(mastered: false)
                try? modelContext.save()
                moveIndex(delta: 1, total: total)
            } label: {
                Label("还需复习", systemImage: "arrow.counterclockwise")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .tint(.orange)

            Button {
                card.markReviewed(mastered: true)
                try? modelContext.save()
                moveIndex(delta: 1, total: total)
            } label: {
                Label("已掌握", systemImage: "checkmark.circle.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(.green)

            Button {
                moveIndex(delta: 1, total: total)
            } label: {
                Image(systemName: "chevron.right")
                    .frame(width: 36, height: 36)
            }
            .buttonStyle(.bordered)
            .disabled(total <= 1)
        }
    }

    private var emptyDeckState: some View {
        VStack(spacing: 14) {
            Spacer()
            Image(systemName: "rectangle.stack.badge.plus")
                .font(.system(size: 52))
                .foregroundStyle(Color.accentColor)

            if notes.isEmpty {
                Text("还没有背诵卡片")
                    .font(.title3.bold())
                Text("你可以拍照识词后一键加入笔记本，或先导入 6 张精选巴西葡语入门卡片体验「点按看解析 + 发音」。")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)

                Button {
                    importStarterCards()
                } label: {
                    Label("导入 6 张巴葡精选入门卡片", systemImage: "sparkles")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)

                Button("去拍照识图添加词卡") {
                    onGoScan()
                }
                .buttonStyle(.bordered)
            } else {
                Text("当前筛选范围内暂无卡片")
                    .font(.headline)
                Text("可以切换上方分类（例如改为「全部」），或点击「导入精选入门卡」。")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                Button("切换为全部卡片") {
                    filter = .all
                }
                .buttonStyle(.borderedProminent)
            }
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }

    private func syncOrder() {
        let existing = Set(orderedIDs)
        let missing = notes.map(\.id).filter { !existing.contains($0) }
        if !missing.isEmpty {
            orderedIDs = missing + orderedIDs.filter { id in notes.contains { $0.id == id } }
        }
        if currentIndex >= filteredNotes.count {
            currentIndex = max(0, filteredNotes.count - 1)
        }
    }

    private func shuffleDeck() {
        withAnimation(.easeInOut(duration: 0.2)) {
            orderedIDs = filteredNotes.map(\.id).shuffled()
            currentIndex = 0
            isRevealed = false
        }
    }

    private func moveIndex(delta: Int, total: Int) {
        guard total > 0 else { return }
        withAnimation(.easeInOut(duration: 0.2)) {
            isRevealed = false
            currentIndex = (currentIndex + delta + total) % total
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
        syncOrder()
    }
}
