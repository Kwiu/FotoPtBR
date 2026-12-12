import SwiftData
import SwiftUI

/// 笔记详情与个人备注编辑页
struct NoteDetailView: View {
    @Bindable var note: NoteItem
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query private var allNotes: [NoteItem]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let image = ImageStorageService.loadThumbnail(named: note.imageFileName) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .frame(maxHeight: 240)
                        .frame(maxWidth: .infinity)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                }

                // 主词条与发音
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text(note.kind.badgeText)
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Color.accentColor.opacity(0.15))
                            .foregroundStyle(Color.accentColor)
                            .clipShape(Capsule())

                        if !note.partOfSpeechOrGender.isEmpty {
                            Text(note.partOfSpeechOrGender)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        Spacer()

                        Button {
                            note.isMastered.toggle()
                            try? modelContext.save()
                        } label: {
                            Label(
                                note.isMastered ? "已掌握" : "标记已掌握",
                                systemImage: note.isMastered ? "checkmark.seal.fill" : "checkmark.seal"
                            )
                            .font(.caption.weight(.semibold))
                        }
                        .buttonStyle(.bordered)
                        .tint(note.isMastered ? .green : .secondary)
                    }

                    Text(note.ptBrText)
                        .font(.title2.bold())
                        .textSelection(.enabled)

                    if !note.lemma.isEmpty {
                        Text("词典原形：\(note.lemma)")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }

                    PtBrAudioButtons(
                        text: note.ptBrText,
                        keyPrefix: "detail_main_\(note.id.uuidString)"
                    )
                }
                .padding(16)
                .background(Color(.secondarySystemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 16))

                // 中文意思与语法解析
                VStack(alignment: .leading, spacing: 10) {
                    Text("中文意思 / 翻译")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Text(note.meaningZh)
                        .font(.title3.weight(.semibold))

                    if !note.explanationZh.isEmpty {
                        Divider()
                        Text("语法与发音解析")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        Text(note.explanationZh)
                            .font(.body)
                    }
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(.secondarySystemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 16))

                // 关联例句
                if !note.examplePtBr.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("关联巴葡例句")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        Text(note.examplePtBr)
                            .font(.body.weight(.medium))
                            .textSelection(.enabled)
                        if !note.exampleZh.isEmpty {
                            Text(note.exampleZh)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        PtBrAudioButtons(
                            text: note.examplePtBr,
                            keyPrefix: "detail_ex_\(note.id.uuidString)",
                            compact: true
                        )
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(.secondarySystemBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                }

                // 个人学习备注
                VStack(alignment: .leading, spacing: 8) {
                    Text("个人学习备注")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    TextField("记录记忆联想、场景或容易混淆的词...", text: $note.userMemo, axis: .vertical)
                        .lineLimit(3...6)
                        .textFieldStyle(.roundedBorder)
                        .onChange(of: note.userMemo) { _, _ in
                            try? modelContext.save()
                        }

                    HStack {
                        Text("已复习 \(note.reviewCount) 次")
                        Spacer()
                        Text("收藏于 \(note.createdAt.formatted(date: .abbreviated, time: .shortened))")
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
                .padding(16)
                .background(Color(.secondarySystemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 16))

                Button(role: .destructive) {
                    deleteCurrentNote()
                } label: {
                    Label("从笔记本删除", systemImage: "trash")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .padding(.top, 4)
            }
            .padding()
        }
        .navigationTitle("笔记详情")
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
