import Foundation
import SwiftData

/// 笔记条目类型（单词/物品 vs 整句）
enum NoteKind: String, CaseIterable, Codable, Identifiable, Sendable {
    case word
    case sentence

    var id: String { rawValue }

    var titleZh: String {
        switch self {
        case .word:
            return "单词·物品"
        case .sentence:
            return "句子"
        }
    }

    var badgeText: String {
        switch self {
        case .word:
            return "词条"
        case .sentence:
            return "整句"
        }
    }
}

/// SwiftData 持久化笔记本与单词卡片条目
@Model
final class NoteItem {
    var id: UUID
    var kindRaw: String
    var ptBrText: String
    var lemma: String
    var partOfSpeechOrGender: String
    var meaningZh: String
    var explanationZh: String
    var examplePtBr: String
    var exampleZh: String
    var userMemo: String
    var imageFileName: String?
    var reviewCount: Int
    var isMastered: Bool
    var lastReviewedAt: Date?
    var createdAt: Date

    var kind: NoteKind {
        get { NoteKind(rawValue: kindRaw) ?? .word }
        set { kindRaw = newValue.rawValue }
    }

    init(
        id: UUID = UUID(),
        kind: NoteKind,
        ptBrText: String,
        lemma: String = "",
        partOfSpeechOrGender: String = "",
        meaningZh: String,
        explanationZh: String = "",
        examplePtBr: String = "",
        exampleZh: String = "",
        userMemo: String = "",
        imageFileName: String? = nil,
        reviewCount: Int = 0,
        isMastered: Bool = false,
        lastReviewedAt: Date? = nil,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.kindRaw = kind.rawValue
        self.ptBrText = ptBrText
        self.lemma = lemma
        self.partOfSpeechOrGender = partOfSpeechOrGender
        self.meaningZh = meaningZh
        self.explanationZh = explanationZh
        self.examplePtBr = examplePtBr
        self.exampleZh = exampleZh
        self.userMemo = userMemo
        self.imageFileName = imageFileName
        self.reviewCount = reviewCount
        self.isMastered = isMastered
        self.lastReviewedAt = lastReviewedAt
        self.createdAt = createdAt
    }

    /// 标记一次卡片复习结果
    func markReviewed(mastered: Bool) {
        self.reviewCount += 1
        self.isMastered = mastered
        self.lastReviewedAt = Date()
    }
}

/// 新安装用户可一键导入的精选巴西葡语入门卡片数据
struct StarterCardSeed: Sendable {
    let kind: NoteKind
    let ptBrText: String
    let lemma: String
    let partOfSpeechOrGender: String
    let meaningZh: String
    let explanationZh: String
    let examplePtBr: String
    let exampleZh: String

    func toNoteItem() -> NoteItem {
        NoteItem(
            kind: kind,
            ptBrText: ptBrText,
            lemma: lemma,
            partOfSpeechOrGender: partOfSpeechOrGender,
            meaningZh: meaningZh,
            explanationZh: explanationZh,
            examplePtBr: examplePtBr,
            exampleZh: exampleZh
        )
    }
}

extension NoteItem {
    static let starterSeeds: [StarterCardSeed] = [
        StarterCardSeed(
            kind: .word,
            ptBrText: "o celular",
            lemma: "celular",
            partOfSpeechOrGender: "阳性名词 (m.)",
            meaningZh: "手机",
            explanationZh: "地道巴西葡语用词（欧洲葡语叫 o telemóvel）。词尾 -l 在巴西常发接近 /u/ 的音，复数为 os celulares。",
            examplePtBr: "Meu celular está sem bateria.",
            exampleZh: "我的手机没电了。"
        ),
        StarterCardSeed(
            kind: .word,
            ptBrText: "o suco de laranja",
            lemma: "suco",
            partOfSpeechOrGender: "阳性名词短语 (m.)",
            meaningZh: "橙汁",
            explanationZh: "巴西表达「果汁」用 o suco（欧洲葡语用 sumo）。de laranja 表示「橙子的」，在巴西餐厅点单非常高频。",
            examplePtBr: "Eu queria um suco de laranja natural, por favor.",
            exampleZh: "请给我一杯鲜榨橙汁。"
        ),
        StarterCardSeed(
            kind: .word,
            ptBrText: "a xícara de café",
            lemma: "xícara",
            partOfSpeechOrGender: "阴性名词短语 (f.)",
            meaningZh: "咖啡杯（一杯咖啡）",
            explanationZh: "xícara 为阴性名词（搭配定冠词 a），重音在倒数第三个音节 xí；x 在此发类似英文 sh 的音。",
            examplePtBr: "Ela toma uma xícara de café todas as manhãs.",
            exampleZh: "她每天早上喝一杯咖啡。"
        ),
        StarterCardSeed(
            kind: .word,
            ptBrText: "o pão de queijo",
            lemma: "pão",
            partOfSpeechOrGender: "阳性名词短语 (m.)",
            meaningZh: "巴西奶酪面包",
            explanationZh: "巴西最具代表性的国民小吃。pão 中带有鼻化双元音 ão，复数为 os pães de queijo。",
            examplePtBr: "Esse pão de queijo acabou de sair do forno!",
            exampleZh: "这个奶酪面包刚出炉！"
        ),
        StarterCardSeed(
            kind: .sentence,
            ptBrText: "Quanto custa isso, por favor?",
            lemma: "custar",
            partOfSpeechOrGender: "日常购物整句",
            meaningZh: "请问这个多少钱？",
            explanationZh: "逐词拆解：Quanto（多少）+ custa（动词 custar“花费”现在时第三人称单数）+ isso（这个）+ por favor（请）。",
            examplePtBr: "Com licença, quanto custa esta garrafa de água?",
            exampleZh: "打扰一下，这瓶水多少钱？"
        ),
        StarterCardSeed(
            kind: .sentence,
            ptBrText: "Eu estou aprendendo português do Brasil.",
            lemma: "aprender",
            partOfSpeechOrGender: "进行时表达整句",
            meaningZh: "我正在学习巴西葡萄牙语。",
            explanationZh: "典型巴葡进行时结构：estar（estou 第一人称单数）+ 动词现在分词 -ndo（aprendendo）。do = de + o 的缩合。",
            examplePtBr: "Você pode falar mais devagar? Eu estou aprendendo português.",
            exampleZh: "您可以说慢一点吗？我正在学葡萄牙语。"
        )
    ]
}
