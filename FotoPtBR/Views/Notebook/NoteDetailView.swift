import SwiftData
import SwiftUI

/// 笔记详情页（DESIGN.md Utility Card + 照片单一投影）
struct NoteDetailView: View {
    @Bindable var note: NoteItem
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query private var allNotes: [NoteItem]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.Spacing.md) {
                if let image = ImageStorageService.loadThumbnail(named: note.imageFileName) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .frame(maxHeight: 240)
                        .frame(maxWidth: .infinity)
                        .clipShape(RoundedRectangle(cornerRadius: DS.Radius.sm))
                        .applePhotoShadow()
                        .padding(.bottom, DS.Spacing.xs)
                }

                // 主词条与发音
                VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                    HStack {
                        Text(note.partOfSpeechOrGender.isEmpty ? note.kind.badgeText : note.partOfSpeechOrGender)
                            .font(DS.TypeFont.finePrint)
                            .tracking(-0.12)
                            .foregroundStyle(DS.Palette.inkMuted48)

                        Spacer()

                        Button {
                            note.isMastered.toggle()
                            try? modelContext.save()
                        } label: {
                            Text(note.isMastered ? "已掌握" : "掌握")
                                .font(DS.TypeFont.caption)
                                .tracking(-0.224)
                                .foregroundStyle(note.isMastered ? DS.Palette.canvas : DS.Palette.primary)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 6)
                                .background(note.isMastered ? DS.Palette.primary : DS.Palette.canvas)
                                .clipShape(Capsule())
                                .overlay(
                                    Capsule()
                                        .stroke(DS.Palette.primary, lineWidth: 1)
                                )
                        }
                        .buttonStyle(AppleScaleButtonStyle())
                    }

                    Text(note.ptBrText)
                        .font(DS.TypeFont.lead)
                        .tracking(-0.28)
                        .foregroundStyle(DS.Palette.ink)
                        .textSelection(.enabled)

                    if !note.lemma.isEmpty {
                        Text(note.lemma)
                            .font(DS.TypeFont.caption)
                            .tracking(-0.224)
                            .foregroundStyle(DS.Palette.inkMuted48)
                    }

                    PtBrAudioButtons(
                        text: note.ptBrText,
                        keyPrefix: "detail_main_\(note.id.uuidString)"
                    )
                }
                .appleUtilityCard(padding: DS.Spacing.lg)

                // 中文意思与语法解析
                VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                    Text(note.meaningZh)
                        .font(DS.TypeFont.leadAiry)
                        .foregroundStyle(DS.Palette.ink)

                    if !note.explanationZh.isEmpty {
                        Rectangle()
                            .fill(DS.Palette.dividerSoft)
                            .frame(height: 1)

                        Text(note.explanationZh)
                            .font(DS.TypeFont.body)
                            .tracking(-0.374)
                            .lineSpacing(6)
                            .foregroundStyle(DS.Palette.inkMuted80)
                    }
                }
                .appleUtilityCard(padding: DS.Spacing.lg)

                // 关联例句
                if !note.examplePtBr.isEmpty && note.examplePtBr != note.ptBrText {
                    VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                        Text(note.examplePtBr)
                            .font(DS.TypeFont.body)
                            .tracking(-0.374)
                            .lineSpacing(6)
                            .foregroundStyle(DS.Palette.ink)
                            .textSelection(.enabled)

                        if !note.exampleZh.isEmpty {
                            Text(note.exampleZh)
                                .font(DS.TypeFont.caption)
                                .tracking(-0.224)
                                .foregroundStyle(DS.Palette.inkMuted48)
                        }

                        PtBrAudioButtons(
                            text: note.examplePtBr,
                            keyPrefix: "detail_ex_\(note.id.uuidString)",
                            compact: true
                        )
                    }
                    .appleUtilityCard(padding: DS.Spacing.lg)
                }

                // 个人备注
                VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                    TextField("备注", text: $note.userMemo, axis: .vertical)
                        .font(DS.TypeFont.body)
                        .tracking(-0.374)
                        .foregroundStyle(DS.Palette.ink)
                        .lineLimit(2...5)
                        .onChange(of: note.userMemo) { _, _ in
                            try? modelContext.save()
                        }

                    Rectangle()
                        .fill(DS.Palette.dividerSoft)
                        .frame(height: 1)

                    HStack {
                        Text("复习 \(note.reviewCount) 次")
                        Spacer()
                        Text(note.createdAt.formatted(date: .abbreviated, time: .shortened))
                    }
                    .font(DS.TypeFont.finePrint)
                    .tracking(-0.12)
                    .foregroundStyle(DS.Palette.inkMuted48)
                }
                .appleUtilityCard(padding: DS.Spacing.lg)

                HStack {
                    Spacer()
                    Button(role: .destructive) {
                        deleteCurrentNote()
                    } label: {
                        Text("删除笔记")
                            .font(DS.TypeFont.body)
                            .tracking(-0.374)
                            .foregroundStyle(DS.Palette.inkMuted48)
                            .padding(.vertical, DS.Spacing.sm)
                    }
                    Spacer()
                }
            }
            .padding(DS.Spacing.lg)
        }
        .background(DS.Palette.parchment.ignoresSafeArea())
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func deleteCurrentNote() {
        let fileName = note.imageFileName
        let currentID = note.id
        modelContext.delete(note)
        try? modelContext.save()

        if let fileName,
           !allNotes.contains(where: { $0.id != currentID && $0.imageFileName == fileName }) {
            ImageStorageService.deleteThumbnail(named: fileName)
        }
        dismiss()
    }
}
