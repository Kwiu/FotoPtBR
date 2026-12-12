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
            return "待学"
        }
    }
}

/// 单词卡片背诵（DESIGN.md 昼间画廊风格：正面单词发音，轻点一下翻出意思、翻译与解析）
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

    var body: some View {
        VStack(spacing: 0) {
            headerBand

            if let card = currentNote {
                ScrollView {
                    flashcardBody(card)
                        .padding(.horizontal, DS.Spacing.lg)
                        .padding(.top, DS.Spacing.lg)
                        .padding(.bottom, DS.Spacing.md)
                }

                studyControls(for: card, total: filteredNotes.count)
                    .padding(.horizontal, DS.Spacing.lg)
                    .padding(.vertical, DS.Spacing.md)
            } else {
                emptyDeckState
                    .padding(.horizontal, DS.Spacing.lg)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(DS.Palette.parchment.ignoresSafeArea())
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

    private var headerBand: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            HStack(alignment: .center) {
                Text("词卡")
                    .font(DS.TypeFont.displayMd)
                    .tracking(-0.374)
                    .foregroundStyle(DS.Palette.ink)

                Spacer()

                if !filteredNotes.isEmpty {
                    let safeCurrent = min(currentIndex + 1, filteredNotes.count)
                    Text("\(safeCurrent) / \(filteredNotes.count)")
                        .font(DS.TypeFont.caption)
                        .tracking(-0.224)
                        .foregroundStyle(DS.Palette.inkMuted48)
                }

                if filteredNotes.count > 1 {
                    AppleCircularIconButton(
                        systemImage: "shuffle",
                        foreground: DS.Palette.ink,
                        background: DS.Palette.parchment
                    ) {
                        shuffleDeck()
                    }
                }
            }

            HStack(spacing: DS.Spacing.xs) {
                ForEach(FlashcardFilter.allCases) { item in
                    AppleOptionChip(
                        title: item.titleZh,
                        isSelected: filter == item
                    ) {
                        filter = item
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

    private func flashcardBody(_ card: NoteItem) -> some View {
        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            HStack {
                Text(card.partOfSpeechOrGender.isEmpty ? card.kind.badgeText : card.partOfSpeechOrGender)
                    .font(DS.TypeFont.finePrint)
                    .tracking(-0.12)
                    .foregroundStyle(DS.Palette.inkMuted48)

                Spacer()

                if card.isMastered {
                    Circle()
                        .fill(DS.Palette.primary)
                        .frame(width: 8, height: 8)
                }
            }

            if let uiImage = ImageStorageService.loadThumbnail(named: card.imageFileName) {
                HStack {
                    Spacer()
                    Image(uiImage: uiImage)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 88, height: 66)
                        .clipShape(RoundedRectangle(cornerRadius: DS.Radius.sm))
                        .applePhotoShadow()
                    Spacer()
                }
            }

            VStack(spacing: DS.Spacing.md) {
                Text(card.ptBrText)
                    .font(card.kind == .word ? DS.TypeFont.displayMd : DS.TypeFont.leadAiry)
                    .tracking(card.kind == .word ? -0.374 : 0)
                    .foregroundStyle(DS.Palette.ink)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)

                PtBrAudioButtons(
                    text: card.ptBrText,
                    keyPrefix: "card_front_\(card.id.uuidString)"
                )
            }
            .padding(.vertical, DS.Spacing.lg)

            if isRevealed {
                Rectangle()
                    .fill(DS.Palette.dividerSoft)
                    .frame(height: 1)

                VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                    Text(card.meaningZh)
                        .font(DS.TypeFont.leadAiry)
                        .foregroundStyle(DS.Palette.ink)

                    if !card.lemma.isEmpty {
                        Text(card.lemma)
                            .font(DS.TypeFont.caption)
                            .tracking(-0.224)
                            .foregroundStyle(DS.Palette.inkMuted48)
                    }

                    if !card.explanationZh.isEmpty {
                        Text(card.explanationZh)
                            .font(DS.TypeFont.body)
                            .tracking(-0.374)
                            .lineSpacing(6)
                            .foregroundStyle(DS.Palette.inkMuted80)
                    }

                    if !card.examplePtBr.isEmpty && card.examplePtBr != card.ptBrText {
                        Rectangle()
                            .fill(DS.Palette.dividerSoft)
                            .frame(height: 1)
                            .padding(.vertical, DS.Spacing.xxs)

                        Text(card.examplePtBr)
                            .font(DS.TypeFont.body)
                            .tracking(-0.374)
                            .lineSpacing(6)
                            .foregroundStyle(DS.Palette.ink)

                        if !card.exampleZh.isEmpty {
                            Text(card.exampleZh)
                                .font(DS.TypeFont.caption)
                                .tracking(-0.224)
                                .foregroundStyle(DS.Palette.inkMuted48)
                        }

                        PtBrAudioButtons(
                            text: card.examplePtBr,
                            keyPrefix: "card_ex_\(card.id.uuidString)",
                            compact: true
                        )
                    }

                    if !card.userMemo.isEmpty {
                        Text(card.userMemo)
                            .font(DS.TypeFont.caption)
                            .tracking(-0.224)
                            .foregroundStyle(DS.Palette.inkMuted48)
                    }
                }
                .transition(.opacity)
            }
        }
        .frame(minHeight: 330, alignment: .topLeading)
        .appleUtilityCard(padding: DS.Spacing.xl)
        .contentShape(Rectangle())
        .onTapGesture {
            withAnimation(.easeOut(duration: 0.18)) {
                isRevealed.toggle()
            }
        }
    }

    private func studyControls(for card: NoteItem, total: Int) -> some View {
        HStack(spacing: DS.Spacing.xs) {
            AppleCircularIconButton(
                systemImage: "chevron.left",
                foreground: total > 1 ? DS.Palette.ink : DS.Palette.inkMuted48,
                background: DS.Palette.canvas
            ) {
                moveIndex(delta: -1, total: total)
            }
            .disabled(total <= 1)

            Spacer()

            AppleSecondaryPillButton(
                title: "再记",
                fillColor: DS.Palette.canvas
            ) {
                card.markReviewed(mastered: false)
                try? modelContext.save()
                moveIndex(delta: 1, total: total)
            }

            ApplePrimaryPillButton(title: "掌握") {
                card.markReviewed(mastered: true)
                try? modelContext.save()
                moveIndex(delta: 1, total: total)
            }

            Spacer()

            AppleCircularIconButton(
                systemImage: "chevron.right",
                foreground: total > 1 ? DS.Palette.ink : DS.Palette.inkMuted48,
                background: DS.Palette.canvas
            ) {
                moveIndex(delta: 1, total: total)
            }
            .disabled(total <= 1)
        }
    }

    private var emptyDeckState: some View {
        VStack(spacing: DS.Spacing.lg) {
            Spacer()

            Text("暂无词卡")
                .font(DS.TypeFont.tagline)
                .tracking(0.231)
                .foregroundStyle(DS.Palette.ink)

            if notes.isEmpty {
                HStack(spacing: DS.Spacing.sm) {
                    ApplePrimaryPillButton(title: "导入示例") {
                        importStarterCards()
                    }
                    AppleSecondaryPillButton(
                        title: "识图",
                        fillColor: DS.Palette.parchment
                    ) {
                        onGoScan()
                    }
                }
            } else {
                AppleSecondaryPillButton(
                    title: "查看全部",
                    fillColor: DS.Palette.parchment
                ) {
                    filter = .all
                }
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
        withAnimation(.easeOut(duration: 0.18)) {
            orderedIDs = filteredNotes.map(\.id).shuffled()
            currentIndex = 0
            isRevealed = false
        }
    }

    private func moveIndex(delta: Int, total: Int) {
        guard total > 0 else { return }
        withAnimation(.easeOut(duration: 0.16)) {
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
