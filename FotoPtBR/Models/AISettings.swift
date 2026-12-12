import Foundation

/// DeepSeek 预设模型选项
enum DeepSeekModelOption: String, CaseIterable, Identifiable, Codable, Sendable {
    case deepseekFlash = "deepseek-flash"
    case deepseekChat = "deepseek-chat"
    case custom = "custom"

    var id: String { rawValue }

    var titleZh: String {
        switch self {
        case .deepseekFlash:
            return "deepseek-flash（推荐 · 原生识图）"
        case .deepseekChat:
            return "deepseek-chat（配合端侧 Vision 辅助）"
        case .custom:
            return "自定义模型名"
        }
    }
}

/// 持久化在 UserDefaults 中的 DeepSeek 与语音偏好配置（API Key 单独存入 Keychain）
struct AISettings: Codable, Equatable, Sendable {
    var baseURL: String
    var modelName: String
    var preferSlowSpeech: Bool
    var enableLocalVisionAssist: Bool

    static let defaultBaseURL = "https://api.deepseek.com"
    static let defaultModelName = "deepseek-flash"

    private static let storageKey = "com.kw.fotoptbr.aiSettings"

    init(
        baseURL: String = AISettings.defaultBaseURL,
        modelName: String = AISettings.defaultModelName,
        preferSlowSpeech: Bool = false,
        enableLocalVisionAssist: Bool = true
    ) {
        self.baseURL = baseURL
        self.modelName = modelName
        self.preferSlowSpeech = preferSlowSpeech
        self.enableLocalVisionAssist = enableLocalVisionAssist
    }

    var selectedOption: DeepSeekModelOption {
        if modelName == DeepSeekModelOption.deepseekFlash.rawValue {
            return .deepseekFlash
        } else if modelName == DeepSeekModelOption.deepseekChat.rawValue {
            return .deepseekChat
        } else {
            return .custom
        }
    }

    /// 规范化拼接 /chat/completions 接口地址
    var chatCompletionsURL: URL? {
        var cleaned = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.isEmpty {
            cleaned = AISettings.defaultBaseURL
        }
        while cleaned.hasSuffix("/") {
            cleaned.removeLast()
        }
        if !cleaned.hasSuffix("/chat/completions") {
            cleaned += "/chat/completions"
        }
        return URL(string: cleaned)
    }

    static func load() -> AISettings {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let decoded = try? JSONDecoder().decode(AISettings.self, from: data) else {
            return AISettings()
        }
        return decoded
    }

    func save() {
        if let encoded = try? JSONEncoder().encode(self) {
            UserDefaults.standard.set(encoded, forKey: AISettings.storageKey)
        }
    }
}
