import Foundation

/// 拍照/选图后的识别模式
enum AnalysisMode: String, CaseIterable, Identifiable, Codable, Sendable {
    case smartBoth
    case objectsOnly
    case textOnly

    var id: String { rawValue }

    var titleZh: String {
        switch self {
        case .smartBoth:
            return "智能全识"
        case .objectsOnly:
            return "仅识物体"
        case .textOnly:
            return "仅识文字"
        }
    }

    var subtitleZh: String {
        switch self {
        case .smartBoth:
            return "同时识别物体名称与图中文字"
        case .objectsOnly:
            return "专攻物品在巴西葡语中的叫法"
        case .textOnly:
            return "专攻菜单/包装/路牌文字逐词拆解"
        }
    }

    var systemImage: String {
        switch self {
        case .smartBoth:
            return "sparkles"
        case .objectsOnly:
            return "cube.transparent"
        case .textOnly:
            return "text.viewfinder"
        }
    }
}

/// DeepSeek 返回的整张照片结构化解析结果
struct PhotoAnalysisResult: Codable, Equatable, Sendable {
    var sceneSummaryZh: String
    var objects: [RecognizedObjectItem]
    var textSegments: [RecognizedTextSegment]

    enum CodingKeys: String, CodingKey {
        case sceneSummaryZh
        case objects
        case textSegments
    }

    init(
        sceneSummaryZh: String = "",
        objects: [RecognizedObjectItem] = [],
        textSegments: [RecognizedTextSegment] = []
    ) {
        self.sceneSummaryZh = sceneSummaryZh
        self.objects = objects
        self.textSegments = textSegments
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.sceneSummaryZh = try container.decodeIfPresent(String.self, forKey: .sceneSummaryZh) ?? ""
        self.objects = try container.decodeIfPresent([RecognizedObjectItem].self, forKey: .objects) ?? []
        self.textSegments = try container.decodeIfPresent([RecognizedTextSegment].self, forKey: .textSegments) ?? []
    }

    /// 清洗大模型可能附带的 Markdown 代码块围栏或前后说明文字，提取纯 JSON 对象字符串
    static func sanitizeJSONString(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let firstBrace = trimmed.firstIndex(of: "{"),
              let lastBrace = trimmed.lastIndex(of: "}") else {
            return trimmed
        }
        if firstBrace <= lastBrace {
            return String(trimmed[firstBrace...lastBrace])
        }
        return trimmed
    }
}

/// 识物卡片条目：图片中识别出的单个物体（巴西葡语）
struct RecognizedObjectItem: Identifiable, Codable, Equatable, Sendable {
    let id: UUID
    var namePtBr: String
    var lemma: String
    var gender: String
    var pluralPtBr: String
    var meaningZh: String
    var pronunciationTipZh: String
    var usageNoteZh: String
    var examplePtBr: String
    var exampleZh: String

    enum CodingKeys: String, CodingKey {
        case namePtBr
        case lemma
        case gender
        case pluralPtBr
        case meaningZh
        case pronunciationTipZh
        case usageNoteZh
        case examplePtBr
        case exampleZh
    }

    init(
        id: UUID = UUID(),
        namePtBr: String,
        lemma: String = "",
        gender: String = "",
        pluralPtBr: String = "",
        meaningZh: String,
        pronunciationTipZh: String = "",
        usageNoteZh: String = "",
        examplePtBr: String = "",
        exampleZh: String = ""
    ) {
        self.id = id
        self.namePtBr = namePtBr
        self.lemma = lemma
        self.gender = gender
        self.pluralPtBr = pluralPtBr
        self.meaningZh = meaningZh
        self.pronunciationTipZh = pronunciationTipZh
        self.usageNoteZh = usageNoteZh
        self.examplePtBr = examplePtBr
        self.exampleZh = exampleZh
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = UUID()
        self.namePtBr = try container.decodeIfPresent(String.self, forKey: .namePtBr) ?? ""
        self.lemma = try container.decodeIfPresent(String.self, forKey: .lemma) ?? ""
        self.gender = try container.decodeIfPresent(String.self, forKey: .gender) ?? ""
        self.pluralPtBr = try container.decodeIfPresent(String.self, forKey: .pluralPtBr) ?? ""
        self.meaningZh = try container.decodeIfPresent(String.self, forKey: .meaningZh) ?? ""
        self.pronunciationTipZh = try container.decodeIfPresent(String.self, forKey: .pronunciationTipZh) ?? ""
        self.usageNoteZh = try container.decodeIfPresent(String.self, forKey: .usageNoteZh) ?? ""
        self.examplePtBr = try container.decodeIfPresent(String.self, forKey: .examplePtBr) ?? ""
        self.exampleZh = try container.decodeIfPresent(String.self, forKey: .exampleZh) ?? ""
    }
}

/// 识字片段：图中识别出的一个自然句或独立短语及其逐词拆解
struct RecognizedTextSegment: Identifiable, Codable, Equatable, Sendable {
    let id: UUID
    var sentencePtBr: String
    var translationZh: String
    var grammarSummaryZh: String
    var words: [WordBreakdownItem]

    enum CodingKeys: String, CodingKey {
        case sentencePtBr
        case translationZh
        case grammarSummaryZh
        case words
    }

    init(
        id: UUID = UUID(),
        sentencePtBr: String,
        translationZh: String,
        grammarSummaryZh: String = "",
        words: [WordBreakdownItem] = []
    ) {
        self.id = id
        self.sentencePtBr = sentencePtBr
        self.translationZh = translationZh
        self.grammarSummaryZh = grammarSummaryZh
        self.words = words
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = UUID()
        self.sentencePtBr = try container.decodeIfPresent(String.self, forKey: .sentencePtBr) ?? ""
        self.translationZh = try container.decodeIfPresent(String.self, forKey: .translationZh) ?? ""
        self.grammarSummaryZh = try container.decodeIfPresent(String.self, forKey: .grammarSummaryZh) ?? ""
        self.words = try container.decodeIfPresent([WordBreakdownItem].self, forKey: .words) ?? []
    }
}

/// 逐词翻译与语法解释条目
struct WordBreakdownItem: Identifiable, Codable, Equatable, Sendable {
    let id: UUID
    var surface: String
    var lemma: String
    var partOfSpeech: String
    var meaningZh: String
    var explanationZh: String

    enum CodingKeys: String, CodingKey {
        case surface
        case lemma
        case partOfSpeech
        case meaningZh
        case explanationZh
    }

    init(
        id: UUID = UUID(),
        surface: String,
        lemma: String = "",
        partOfSpeech: String = "",
        meaningZh: String,
        explanationZh: String = ""
    ) {
        self.id = id
        self.surface = surface
        self.lemma = lemma
        self.partOfSpeech = partOfSpeech
        self.meaningZh = meaningZh
        self.explanationZh = explanationZh
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = UUID()
        self.surface = try container.decodeIfPresent(String.self, forKey: .surface) ?? ""
        self.lemma = try container.decodeIfPresent(String.self, forKey: .lemma) ?? ""
        self.partOfSpeech = try container.decodeIfPresent(String.self, forKey: .partOfSpeech) ?? ""
        self.meaningZh = try container.decodeIfPresent(String.self, forKey: .meaningZh) ?? ""
        self.explanationZh = try container.decodeIfPresent(String.self, forKey: .explanationZh) ?? ""
    }
}
